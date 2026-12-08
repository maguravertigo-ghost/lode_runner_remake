## Game data container / contain methods to manage levels/player data
class_name Game_class
extends Node2D

# params~

@export var Stage_TILES:TileMapLayer
@export var Game_Window:Panel
@export var CAM_link:CAMERA_class

@export var Debug_Window:Panel

@export var pixel_font:PixelFont

var LEVEL:int = 1

var LIVES:int = 99
var GOLD_TOTAL:int = 0
var BOT_TOTAL:int = 0

var SCORE:int = G.ZERO # ???

var GRID:Array[PackedInt32Array] = []
# Immutable navigation terrain: dug holes and trapped bots must not change it.
var PATH_GRID:Array[PackedInt32Array] = []
var GOLD_GRID:Array[PackedInt32Array] = []

@export var hole_open_seconds:float = 160.0 / 60.0
var HOLES_ARR:Array[Hole_delay_counter_class] = []
# Bricks remain solid until the dissolve animation has finished.
var dissolving_holes:Dictionary = {}

var Secret_Ladder_index_vec:Vector2i

var Tile_names:Array
var State_names:Array

var Player_link:Hero_class
var BOTS_ARR:Array[Bot_class]
var GOLD_ARR:Array = []

# Round-robin diagnostic path pool: one bot route per interval.
const BotPaths = preload("res://SCRIPTS/GAMEPLAY/bot_paths.gd")
@export var bot_path_interval:float = 0.1
var bot_pathfinder = BotPaths.new()
var bot_debug_paths:Dictionary = {}
# FIFO requests and exclusive claims for the next cell of a moving bot.
var bot_step_queues:Dictionary = {}
var bot_step_claims:Dictionary = {}
var bot_step_requests:Dictionary = {}
var bot_path_cursor:int = 0
var bot_path_timer:float = 0.0
var bot_path_goal:Vector2i = Vector2i(-1, -1)

var Effects_ARR:Array = ["particles_A", "particles_B", "particles_C"]

# methods~
func _ready() -> void:
	# ~
	G.GAME = self
	G.CAM = CAM_link
	
	# tile Names~
	Tile_names = G.Tile.keys()
	State_names = Character_class.States.keys()
	
	Game_Window.clip_contents = true
	
	GOLD_TOTAL = 0
	BOT_TOTAL = 0
	
	# init level~
	Init_Stage()
	PATH_GRID.clear()
	for row:PackedInt32Array in GRID:
		PATH_GRID.append(row.duplicate())
	# The concealed exit does not become a ladder until it is revealed.
	for row in G.Rows:
		for column in G.Columns:
			if PATH_GRID[row][column] == G.Tile.WIN_LADDER:
				PATH_GRID[row][column] = G.EMPTY_CELL
	
	G.GAME.update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)

func _process(delta: float) -> void:
	update_bot_path_pool(delta)
	# A bot arriving while a brick is dissolving cancels the dig.
	for cell:Vector2i in dissolving_holes.keys():
		var hole:Object_class = dissolving_holes[cell]
		if is_instance_valid(hole) and hole.Body.speed_scale > 0.0 and hole.Body.frame < hole.Body.sprite_frames.get_frame_count("bricks_dissolve") - 1 and bot_stands_on_brick(cell):
			hole.Body.speed_scale = -1.0

	# Iterate backwards: several holes can expire during the same frame.
	for index in range(HOLES_ARR.size() - 1, -1, -1):
		var counter:Hole_delay_counter_class = HOLES_ARR[index]
		counter.delay_value -= delta
		if counter.delay_value <= 0:
			Regen_Hole_in_the_floor(counter.index_pos)
			HOLES_ARR.remove_at(index)
			counter.free()

func update_bot_path_pool(delta:float) -> void:
	if not is_instance_valid(Player_link) or BOTS_ARR.is_empty() or PATH_GRID.is_empty():
		return
	# Refresh the shared field immediately on a cell change. Individual
	# routes are diagnostic only and may be refreshed round-robin.
	var goal:Vector2i = bot_pathfinder.project_goal(self, cell_from_position(Player_link.position))
	if goal != bot_path_goal or bot_pathfinder.distances.is_empty():
		bot_pathfinder.recalculate(self, goal)
		bot_path_goal = goal
	bot_path_timer += delta
	if bot_path_timer < maxf(bot_path_interval, 0.001):
		return
	bot_path_timer = 0.0
	bot_path_cursor %= BOTS_ARR.size()
	var bot:Bot_class = BOTS_ARR[bot_path_cursor]
	bot_path_cursor = (bot_path_cursor + 1) % BOTS_ARR.size()
	if is_instance_valid(bot) and bot.state != Character_class.STATE_DIE and bot.state != Character_class.STATE_RESPAWN and bot.state != Character_class.STATE_TRAPPED:
		bot_debug_paths[bot] = bot_pathfinder.make_path(self, cell_from_position(bot.position))
	else:
		bot_debug_paths.erase(bot)

func clear_bot_step(bot:Bot_class) -> void:
	if bot_step_requests.has(bot):
		var cell:Vector2i = bot_step_requests[bot]
		if bot_step_queues.has(cell):
			var queue:Array = bot_step_queues[cell]
			queue.erase(bot)
			if queue.is_empty():
				bot_step_queues.erase(cell)
		bot_step_requests.erase(bot)
	for cell:Vector2i in bot_step_claims.keys():
		if bot_step_claims[cell] == bot:
			bot_step_claims.erase(cell)

func request_bot_step(bot:Bot_class, target:Vector2i) -> bool:
	if bot_step_requests.get(bot, Vector2i(-1, -1)) != target:
		clear_bot_step(bot)
		if not bot_step_queues.has(target):
			bot_step_queues[target] = []
		bot_step_queues[target].append(bot)
		bot_step_requests[bot] = target
	var queue:Array = bot_step_queues[target]
	if queue.is_empty() or queue[0] != bot:
		return false
	if bot_step_claims.has(target) and bot_step_claims[target] != bot:
		return false
	var target_center:Vector2 = get_position_from_GRID_indexes(target)
	for other:Bot_class in BOTS_ARR:
		if not is_instance_valid(other) or other == bot or other.state == Character_class.STATE_DIE or other.state == Character_class.STATE_RESPAWN:
			continue
		if absf(other.position.x - target_center.x) < G.Box_W and absf(other.position.y - target_center.y) < G.Box_W:
			return false
	bot_step_claims[target] = bot
	return true

func occupied_bot_cells(except:Bot_class) -> Dictionary:
	var occupied:Dictionary = {}
	for bot:Bot_class in BOTS_ARR:
		if is_instance_valid(bot) and bot != except and bot.state != Character_class.STATE_DIE and bot.state != Character_class.STATE_RESPAWN:
			occupied[cell_from_position(bot.position)] = true
	for cell:Vector2i in bot_step_claims:
		if bot_step_claims[cell] != except:
			occupied[cell] = true
	return occupied

func cell_from_position(pos:Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / G.Box_W), floori(pos.y / G.Box_W))

func trapped_bot_at(cell:Vector2i) -> bool:
	for bot:Bot_class in BOTS_ARR:
		if is_instance_valid(bot) and bot.state == Character_class.STATE_TRAPPED and cell_from_position(bot.position) == cell:
			return true
	return false

func bot_stands_on_brick(cell:Vector2i) -> bool:
	# The bot's center must actually be in the cell above the brick.
	var above:Vector2i = cell + Vector2i.UP
	for bot:Bot_class in BOTS_ARR:
		if is_instance_valid(bot) and bot.state != Character_class.STATE_DIE and bot.state != Character_class.STATE_RESPAWN:
			if cell_from_position(bot.position) == above:
				return true
	return false


# stage~
func Init_Stage() -> void:
	clear_GRID()
	
	BOTS_ARR.clear()
	GOLD_ARR.clear()
	
	var Index_vec:Vector2 = Vector2.ZERO
	var Position_vec:Vector2 = Vector2.ZERO
	
	var Used_CELLS:Array[Vector2i] = Stage_TILES.get_used_cells()
	#prints("Used_CELLS : ",Used_CELLS)
	
	var CELL_atlas_coord:Vector2i
	var Object_index:int
	
	for CELL_Index_vec:Vector2i in Used_CELLS:
		CELL_atlas_coord = Stage_TILES.get_cell_atlas_coords(CELL_Index_vec)
		
		Object_index = CELL_atlas_coord.x
		#prints("Object_index : ", (Object_index - 1))
		#prints("CELL_atlas_coord : ",Tile_names[(Object_index - 2)])
		
		GRID[CELL_Index_vec.y][CELL_Index_vec.x] = Object_index
		
		match Object_index:
			G.Tile.HERO:
				create_Player_Character(CELL_Index_vec)
				GRID[CELL_Index_vec.y][CELL_Index_vec.x] = -1
				G.Player.current_cell = GRID[CELL_Index_vec.y][CELL_Index_vec.x]
				G.Player.current_cell_value = G.cell_value_to_String(G.Player.current_cell)
			G.Tile.BOT:
				GRID[CELL_Index_vec.y][CELL_Index_vec.x] = -1
				create_BOT_Character(CELL_Index_vec)
				
				BOT_TOTAL += 1
			G.Tile.GOLD:
				GRID[CELL_Index_vec.y][CELL_Index_vec.x] = -1
				GOLD_create(CELL_Index_vec)
				
				GOLD_TOTAL += 1
				
				Stage_TILES.erase_cell(CELL_Index_vec)
				
			G.Tile.LADDER:
				var Ladder_object:Object_class = create_Object(CELL_Index_vec)
				Ladder_object.Body.play("ladder")
				
				Stage_TILES.erase_cell(CELL_Index_vec)
				
			G.Tile.WIN_LADDER:
				Secret_Ladder_index_vec = CELL_Index_vec
				
				Stage_TILES.erase_cell(CELL_Index_vec)
		
	#prints("GRID : ", GRID)
	#prints("clear_GRID( GOLD_GRID ) : ", GOLD_GRID)

func update_hud(hero_lives: int, gold_found: int, gold_total: int, bots: int) -> void:
	# Формируем строку с иконками (временно #)
	var lives_str = str(hero_lives).pad_zeros(2)
	var gold_str = str(gold_found).pad_zeros(2) + "/" + str(gold_total).pad_zeros(2)
	var bots_str = str(bots).pad_zeros(2)
	
	# Текст с иконками (заменим # на иконки позже)
	var text = "{ " + lives_str + "   | " + gold_str + "   } " + bots_str
	#var text = "TEST PIXEL FONT - Some text = HERE *"
	pixel_font.set_text(text, Color.WHITE)

func clear_GRID() -> void:
	GRID.clear()
	
	GRID.resize(G.Rows)
	
	for yi:int in G.Rows:
		var line_ARR:PackedInt32Array = PackedInt32Array()
		line_ARR.resize(G.Columns)
		line_ARR.fill(G.N_ONE)
		#prints("line_ARR : ", line_ARR)
		GRID[yi] = line_ARR
	
	# gold grid~
	GOLD_GRID.clear()
	
	GOLD_GRID.resize(G.Rows)
	
	for yi:int in G.Rows:
		var line_ARR:PackedInt32Array = PackedInt32Array()
		line_ARR.resize(G.Columns)
		line_ARR.fill(G.ZERO)
		#prints("line_ARR : ", line_ARR)
		GOLD_GRID[yi] = line_ARR
	
	#prints("clear_GRID( GOLD_GRID ) : ", GOLD_GRID)

func get_position_from_GRID_indexes(param_Index_vec:Vector2i) -> Vector2i:
	var x_pos:int = param_Index_vec.x * G.Box_W + G.Box_hW
	var y_pos:int = param_Index_vec.y * G.Box_W + G.Box_hW
	
	return Vector2(x_pos, y_pos)

func create_Player_Character(param_Index_vec:Vector2i) -> void:
	Stage_TILES.erase_cell(param_Index_vec)
	prints("# create_Player_Character~ param_Index_vec: ", param_Index_vec)
	Player_link = G.Player_SRC.instantiate()
	Player_link.position = get_position_from_GRID_indexes(param_Index_vec)
	
	Player_link.setup(Player_link.position.x, Player_link.position.y, param_Index_vec.x, param_Index_vec.y)
	#Character_class.set_x_and_y_position(Player_link, Player_link.position.x, Player_link.position.y)
	#Player_link.Body.play("walk_floor")
	G.CAM.add_child(Player_link)
	
	#G.Observe_Target = Player_link
	
	G.Player = Player_link # transfer player link to global

func create_BOT_Character(param_Index_vec:Vector2i) -> void:
	Stage_TILES.erase_cell(param_Index_vec)
	
	var BOT_link:Bot_class = G.BOT_SRC.instantiate()
	BOT_link.position = get_position_from_GRID_indexes(param_Index_vec)
	
	G.Observe_Target = BOT_link
	
	BOT_link.setup(BOT_link.position.x, BOT_link.position.y, param_Index_vec.x, param_Index_vec.y)
	#BOT_link.Body.play("walk_floor")
	G.CAM.add_child(BOT_link)
	
	BOTS_ARR.push_back(BOT_link)

func create_Object(param_Index_vec:Vector2i) -> Object_class:
	Stage_TILES.erase_cell(param_Index_vec)
	
	var Object_link:Object_class = G.Object_SRC.instantiate()
	Object_link.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(Object_link)
	
	return Object_link

func GOLD_create(param_Index_vec:Vector2i) -> void:
	# Unlike level markers, dropped gold must not erase a ladder, tube or
	# other terrain from the TileMap beneath it.
	var gold_object:Object_class = G.Object_SRC.instantiate()
	gold_object.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(gold_object)
	gold_object.Body.play("gold")
	GOLD_ARR.push_back(gold_object)
	GOLD_GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.GOLD

func GOLD_get(param_Character:Character_class, param_Index_vec:Vector2i) -> void:
	if param_Index_vec.x < 0 or param_Index_vec.x >= G.Columns or param_Index_vec.y < 0 or param_Index_vec.y >= G.Rows:
		return
	if GOLD_GRID[param_Index_vec.y][param_Index_vec.x] != G.Tile.GOLD:
		return
	if not param_Character.playable:
		var bot:Bot_class = param_Character as Bot_class
		if bot == null or bot.gold_pocket != 0 or bot.state == Character_class.STATE_TRAPPED or bot.state == Character_class.STATE_DIE or bot.state == Character_class.STATE_RESPAWN:
			return

	var cell_position:Vector2 = get_position_from_GRID_indexes(param_Index_vec)
	var gold_object:Object_class = null
	for candidate:Object_class in GOLD_ARR:
		if is_instance_valid(candidate) and candidate.position == cell_position:
			gold_object = candidate
			break
	if gold_object == null:
		return

	GOLD_ARR.erase(gold_object)
	gold_object.queue_free()
	GOLD_GRID[param_Index_vec.y][param_Index_vec.x] = 0
	# Several bots can drop gold into the same cell. Keep the grid marker
	# until the last piece has been collected.
	for candidate:Object_class in GOLD_ARR:
		if is_instance_valid(candidate) and candidate.position == cell_position:
			GOLD_GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.GOLD
			break

	var effect:Object_class = G.Object_SRC.instantiate()
	effect._init(true)
	effect.position = cell_position
	G.CAM.add_child(effect)
	effect.Body.play("gold_get")

	if param_Character.playable:
		var hero:Hero_class = param_Character as Hero_class
		hero.GOLD_collected += 1
		if hero.GOLD_collected == GOLD_TOTAL:
			Operate_with_WIN_LADDER()
		update_hud(LIVES, hero.GOLD_collected, GOLD_TOTAL, BOT_TOTAL)
	else:
		(param_Character as Bot_class).gold_pocket = 1

func Make_Hole_in_the_floor(param_Index_vec:Vector2i) -> bool:
	if dissolving_holes.has(param_Index_vec) or bot_stands_on_brick(param_Index_vec):
		return false
	var hole:Object_class = G.Object_SRC.instantiate()
	hole._init(true)
	hole.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(hole)
	dissolving_holes[param_Index_vec] = hole
	hole.object_destroyed.connect(finish_dissolving_hole.bind(param_Index_vec, hole))
	Stage_TILES.erase_cell(param_Index_vec)
	hole.Body.play("bricks_dissolve")

	var effect:Object_class = G.Object_SRC.instantiate()
	effect._init(true)
	effect.position = hole.position - Vector2(0, G.Box_W)
	G.CAM.add_child(effect)
	effect.Body.play(Effects_ARR[randi_range(0, 2)])
	return true

func finish_dissolving_hole(cell:Vector2i, hole:Object_class) -> void:
	dissolving_holes.erase(cell)
	if hole.Body.speed_scale < 0.0:
		Stage_TILES.set_cell(cell, 0, Vector2i(G.Tile.BRICKS, 0))
		return
	GRID[cell.y][cell.x] = G.Tile.TRAP
	Stage_TILES.set_cell(cell, 0, Vector2i(G.Tile.TRAP, 0))
	Create_Hole_Regen_delay(cell)
	# A bot arriving on the last dissolve frame cannot cancel the hole.
	# It may be standing still, so do not rely on a cell-crossing event.
	for bot:Bot_class in BOTS_ARR:
		if is_instance_valid(bot) and (bot.state == Character_class.STATE_IDLE or bot.state == Character_class.STATE_WALK_FLOOR):
			if cell_from_position(bot.position) == cell + Vector2i.UP:
				# Rebase the grid anchor without moving the sprite. In particular,
				# the center may be exactly on a boundary before xi is advanced.
				var bot_cell:Vector2i = cell + Vector2i.UP
				var center:Vector2i = get_position_from_GRID_indexes(bot_cell)
				bot.xi = bot_cell.x
				bot.yi = bot_cell.y
				bot.x = center.x
				bot.y = center.y
				bot.x_offset = int(bot.position.x) - bot.x
				bot.y_offset = int(bot.position.y) - bot.y
				bot.update_cell_info()
				bot.enter_state(bot.STATE_FALLING)


func Create_Hole_Regen_delay(param_Index_vec:Vector2i) -> void:
	var new_Hole_delay_counter:Hole_delay_counter_class = Hole_delay_counter_class.new()
	new_Hole_delay_counter.index_pos = param_Index_vec
	new_Hole_delay_counter.delay_value = hole_open_seconds
	HOLES_ARR.push_back(new_Hole_delay_counter)
	

func Regen_Hole_in_the_floor(param_Index_vec:Vector2i) -> void:
	var Regen_Hole_Object:Object_class = G.Object_SRC.instantiate()
	Regen_Hole_Object._init(true)
	Regen_Hole_Object.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(Regen_Hole_Object)
	Regen_Hole_Object.Body.play("bricks_regen")
	Regen_Hole_Object.object_destroyed.connect(build_Bricks_in_the_floor.bind(param_Index_vec))

func build_Bricks_in_the_floor(param_Index_vec:Vector2i) -> void:
	Stage_TILES.erase_cell(param_Index_vec)
	GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.BRICKS
	Stage_TILES.set_cell(param_Index_vec, 0, Vector2i(G.Tile.BRICKS, 0))

	# During escape xi/yi still refer to the original hole. Use the actual
	# center instead, including for bots that entered by another route.
	for bot:Bot_class in BOTS_ARR:
		if not is_instance_valid(bot) or bot.state == Character_class.STATE_DIE or bot.state == Character_class.STATE_RESPAWN:
			continue
		if cell_from_position(bot.position) == param_Index_vec:
			bot.enter_state(bot.STATE_DIE)
			bot.is_empty_cell = false

	# Player death and restarting the round are not implemented yet.


func Operate_with_WIN_LADDER() -> void:
	var xi_index:int = Secret_Ladder_index_vec.x
	var yi_index:int = Secret_Ladder_index_vec.y
	
	for index:int in range(yi_index, -1, -1):
		var Ladder_object:Object_class = create_Object(Vector2i(xi_index, index))
		Ladder_object.Body.play("win_ladder")
		GRID[index][xi_index] = G.Tile.LADDER
		#prints("G.Tile.LADDER : ", G.Tile.LADDER)
	# play win melody~
