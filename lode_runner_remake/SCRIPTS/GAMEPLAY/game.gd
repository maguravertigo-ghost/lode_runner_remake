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
var GOLD_GRID:Array[PackedInt32Array] = []

var HOLES_ARR:Array[Hole_delay_counter_class] = []

var Secret_Ladder_index_vec:Vector2i

var Tile_names:Array
var State_names:Array

var Player_link:Hero_class
var BOTS_ARR:Array[Character_class]
var GOLD_ARR:Array = []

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
	
	G.GAME.update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)

func _process(_delta: float) -> void:
	if HOLES_ARR.size() > 0:
		var cut_index:int = -1
		var obj_index:int = -1
		for Hole_delay_obj:Hole_delay_counter_class in HOLES_ARR:
			obj_index += 1
			if Hole_delay_obj == null:
				pass
			else:
				Hole_delay_obj.delay_value -= 1
				if Hole_delay_obj.delay_value == 0:
					Regen_Hole_in_the_floor(Hole_delay_obj.index_pos)
					cut_index = obj_index
					Hole_delay_obj.free()
		
		if cut_index > -1:
			HOLES_ARR.remove_at(cut_index)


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
	
	var BOT_link:Character_class = G.BOT_SRC.instantiate()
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
	var Gold_object:Object_class = create_Object(param_Index_vec)
	Gold_object.Body.play("gold")
	
	GOLD_ARR.push_back(Gold_object)
	
	GOLD_GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.GOLD

func GOLD_get(param_Character:Character_class, param_Index_vec:Vector2i) -> void:
	var gold_grid_cell_value:int = GOLD_GRID[param_Index_vec.y][param_Index_vec.x]
	if gold_grid_cell_value != G.Tile.GOLD:
		return
	
	# in gold cell~ now - (then) find gold object in array~
	var find_index:int = -1
	var x_pos:int = param_Index_vec.x * G.Box_W + G.Box_hW
	var y_pos:int = param_Index_vec.y * G.Box_W + G.Box_hW
	
	for index:int in GOLD_ARR.size():
		if find_index == -1:
			var Gold_object:Object_class = GOLD_ARR[index]
			if Gold_object.position.x == x_pos:
				if Gold_object.position.y == y_pos:
					find_index = index
	
	
	if find_index == -1:
		return
	
	# bot can carry only one gold chunk
	if not param_Character.playable:
		var bot_link = param_Character
		if bot_link.get("gold_pocket") == 1:
			return
	
	var Gold_object:Object_class = GOLD_ARR[find_index]
	GOLD_ARR.erase(Gold_object)
	Gold_object.queue_free()
	
	GOLD_GRID[param_Index_vec.y][param_Index_vec.x] = 0
	
	var get_EFF_Object:Object_class = G.Object_SRC.instantiate()
	get_EFF_Object._init(true)
	get_EFF_Object.position = get_position_from_GRID_indexes(param_Index_vec)
	get_EFF_Object.Body.play("gold_get")
	
	G.CAM.add_child(get_EFF_Object)
	
	# define if it's player`
	if param_Character.playable:
		# P1
		var Hero_link:Hero_class = (param_Character as Hero_class)
		Hero_link.GOLD_collected += 1
		if Hero_link.GOLD_collected == GOLD_TOTAL:
			Operate_with_WIN_LADDER()
		
		update_hud(LIVES, Hero_link.GOLD_collected, GOLD_TOTAL, BOT_TOTAL)
	else:
		# BOT~ get gold in his pocket~
		var bot_link2 = param_Character
		bot_link2.set("gold_pocket", 1)

func Make_Hole_in_the_floor(param_Index_vec:Vector2i) -> void:
	var Hole_Object:Object_class = G.Object_SRC.instantiate()
	Hole_Object._init(true)
	Hole_Object.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(Hole_Object)
	Hole_Object.Body.play("bricks_dissolve")
	
	Hole_Object.object_destroyed.connect(Create_Hole_Regen_delay.bind(param_Index_vec))
	
	Stage_TILES.erase_cell(param_Index_vec)
	GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.TRAP
	Stage_TILES.set_cell(param_Index_vec, 0, Vector2i( G.Tile.TRAP , 0 ))
	load("res://SCRIPTS/CHARACTER/Bot.gd").mark_dirty()
	
	# create~ effect~
	var Effect_Object:Object_class = G.Object_SRC.instantiate()
	Effect_Object._init(true)
	Effect_Object.position = Hole_Object.position
	Effect_Object.position.y -= G.Box_W
	var rand_animimation_index:int = randi_range(0,2)
	G.CAM.add_child(Effect_Object)
	Effect_Object.Body.play(Effects_ARR[rand_animation_index])
	

func Create_Hole_Regen_delay(param_Index_vec:Vector2i) -> void:
	var new_Hole_delay_counter:Hole_delay_counter_class = Hole_delay_counter_class.new()
	new_Hole_delay_counter.index_pos = param_Index_vec
	HOLES_ARR.push_back(new_Hole_delay_counter)
	

func Regen_Hole_in_the_floor(param_Index_vec:Vector2i) -> void:
	var Regen_Hole_Object:Object_class = G.Object_SRC.instantiate()
	Regen_Hole_Object._init(true)
	Regen_Hole_Object.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(Regen_Hole_Object)
	Regen_Hole_Object.Body.play("bricks_regen")
	Regen_Hole_Object.object_destroyed.connect(build_Bricks_in_the_floor.bind(param_Index_vec))

func build_Bricks_in_the_floor(param_Index_vec:Vector2i) -> void:
	#cclear tiles~
	Stage_TILES.erase_cell(param_Index_vec)
	
	# check if BOT - is inside brick~
	var cell_value:int = GRID[param_Index_vec.y][param_Index_vec.x]
	#prints("INSIDE - CHECK~ cell_value = ", Tile_names[cell_value])
	for BOT_link:Character_class in BOTS_ARR:
		if BOT_link != null:
			if BOT_link.state == Character_class.STATE_TRAPPED: # if inside the trap~
				#if cell_value == G.Tile.TRAP:
					#prints("INSIDE - CHECK~ cell_value == G.Tile.TRAP")
				if BOT_link.xi == param_Index_vec.x:
					if BOT_link.yi == param_Index_vec.y:
						prints("WAS CAUGHT")
						BOT_link.enter_state(BOT_link.STATE_DIE)
						BOT_link.is_empty_cell = false
						GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.SOLID # tricky move~ we place ther a solid block - to prevent dissolving
						Stage_TILES.set_cell(param_Index_vec, 0, Vector2i(G.Tile.BRICKS, 0))
						BOT_link.update_cell_info()
						return
	
	# check if player is inside the trap~
	
	GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.BRICKS
	Stage_TILES.set_cell(param_Index_vec, 0, Vector2i(G.Tile.BRICKS, 0))
	load("res://SCRIPTS/CHARACTER/Bot.gd").mark_dirty()
	

func Operate_with_WIN_LADDER() -> void:
	var xi_index:int = Secret_Ladder_index_vec.x
	var yi_index:int = Secret_Ladder_index_vec.y
	
	for index:int in range(yi_index, -1, -1):
		var Ladder_object:Object_class = create_Object(Vector2i(xi_index, index))
		Ladder_object.Body.play("win_ladder")
		GRID[index][xi_index] = G.Tile.LADDER
	load("res://SCRIPTS/CHARACTER/Bot.gd").mark_dirty()
		#prints("G.Tile.LADDER : ", G.Tile.LADDER)
	# play win melody~
