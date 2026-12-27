## Game data container / contain methods to manage levels/player data
class_name Game_class
extends Node2D

# params~

@export var Stage_TILES:TileMapLayer
@export var Game_Window:Panel
@export var CAM_link:CAMERA_class

@export var Debug_Window:Panel

@export var pixel_font:PixelFont

# Hooks for future audio, scoring and level-transition systems.
signal victory_music_requested
signal level_exit_reached(level:int)

# Level and intermission share the same scene; no scene-tree reload.
var gameplay_active:bool = true

# ---- LODE RUNNER WORLD (metroidvania mode) ----
# A separate mode on top of the same room engine: rooms connected by
# doorways, gold that never comes back and a save file. Classic stages
# never look at any of this.
const WORLD_ENTRY_GRACE:float = 1.2
const WORLD_TRANSITION_LOCK:float = 0.4
# Room fade: quick enough to read as one movement, long enough to hide the
# swap of the room under the hero.
const ROOM_FADE_SECONDS:float = 0.18
# A doorway is one movement with no way back: the hero takes a last step over
# the edge (a frozen run frame), the room darkens under him, he slides on the
# dark to the spot he will stand on in the new room, the dark lifts. Long
# enough that standing on an edge and hopping left-right cannot be spammed.
const DOOR_STEP_SECONDS:float = 0.10
const DOOR_SLIDE_SECONDS:float = 0.18
# How deep the room fade sits in the canvas: the room (z 0) is under it, the
# hero is lifted above it for the length of a transition.
const ROOM_FADE_Z:int = 4080
# Breadcrumb trail in the console while the mode is young: if a room fails
# to build the last [WORLD] line tells exactly where it stopped.
const WORLD_LOG:bool = true
var world_mode:bool = false
var world:WorldState_class = null
var world_menu:WorldMenu_class = null
var world_hud:WorldHud_class = null
var world_pause:WorldPauseMenu_class = null
# Rooms of the running world, as the map draws them (LevelLibrary.world_map_rooms).
var world_map_rooms:Array = []
var room_id:String = ""
var room_data:Dictionary = {}
var room_exits:Array = []
# The last door cell that was looked at without a transition, so the console
# tells the author what the door thinks instead of just doing nothing.
var door_probe_cell:Vector2i = Vector2i(-999, -999)
# After a doorway the direction held during the walk is let go once, so the
# hero never bounces straight back. From then on any door may fire at once -
# pressing back walks him back into the room he came from.
var door_armed:bool = true
# The cell the hero was just dropped on: it may be a door (the way back),
# and it must not fire until he steps off it.
var door_entry_cell:Vector2i = Vector2i(-999, -999)
var room_objects:Array = []
var room_rect:Rect2i = Rect2i()
var world_markers:Array[Node2D] = []
var room_crystals:Array[Dictionary] = []
var room_sockets:Array[Dictionary] = []
var save_cell:Vector2i = Vector2i(-1, -1)
# Weapon pickups of the room: cell, weapon id and the marker node.
var room_weapon_items:Array = []
var item_window:ItemWindow_class = null
# The freeze gun is a panic button, not a hose: one charge, then a long
# recharge that starts ticking the moment the charge is spent.
var freeze_charges:int = 0
var freeze_recharge:float = 0.0
var save_lock:bool = false
var entry_grace:float = 0.0
var transition_lock:float = 0.0
var room_busy:bool = false
var level_objects:Node2D
var sparkles:GoldSparkles
var level_library:LevelLibrary = LevelLibrary.new()
var intermission:Intermission_class
var original_level_cells:Dictionary = {}
var transition_rect:ColorRect
# The room fade of a doorway: a black sheet between the room and the hero,
# so the room melts to black while the hero stays visible and keeps moving
# in the open, Castlevania style.
var room_fade:ColorRect
var flow_busy:bool = false
@export var camera_sweep_speed:float = 100.0

var LEVEL:int = 1
var room_origin:Vector2i = Vector2i.ZERO # TileMap coordinates of the upper-left wall
# The special (yellow tinted) blocks of the room: the beam guns move these.
var special_cells:Dictionary = {}
var special_tint:SpecialTint_class = null
# A moved block is a block in the air: it falls one cell at a time until it
# lands. The list holds the cells of the blocks that are still on their way.
var falling_blocks:Array = []
const BLOCK_FALL_SECONDS:float = 0.07
const FREEZE_CHARGES_MAX:int = 1
const FREEZE_RECHARGE_SECONDS:float = 8.0
# The held beam of a ray gun and the block it is dragging right now.
var beam_node:PullBeam_class = null
var block_glide:BlockGlide_class = null
var glide_block_cell:Vector2i = Vector2i(-1, -1)
var room_size:Vector2i = Vector2i.ZERO
# Row 0 is the hidden headroom above the visible room (TileMap y = -1).
var visible_top_row:int = 1

# The last stage of the base game hands over to the congratulations room
# instead of the next stage intro. Clearing this stage ends the shipped
# part of the game; the custom stages after it continue as usual, and the
# level library wraps back to stage 1 when there is nothing left.
const VICTORY_AFTER_LEVEL:int = 50
var victory_room:VictoryRoom_class = null

const START_LIVES:int = 90
const MAX_LIVES:int = 99
const HISCORE_PATH:String = "user://hiscore.cfg"
var LIVES:int = START_LIVES
var GOLD_TOTAL:int = 0
var BOT_TOTAL:int = 0

var SCORE:int = G.ZERO # ???
var HI_SCORE:int = 0
var hiscore_beaten:bool = false

# One random fruit appears at the hero spawn point when the exit opens.
# Bots ignore it; only the hero collects it, for one extra life (max 99).
const BONUS_ITEM_TEX:Texture2D = preload("res://ASSETS/ITEMS/Collection.png")
const BONUS_ITEM_FRAMES:int = 8
var bonus_item:Sprite2D = null
# The random item frame picked this stage and whether the player grabbed
# it - the tally screen replays the same item as a falling bonus.
var bonus_frame:int = 0
var bonus_collected:bool = false
var hero_spawn_index:Vector2i = Vector2i(-1, -1)

# Main menu overlay (logo + menu block) shown before the first game start.
var menu:MainMenu_class = null
var menu_active:bool = false
var game_over_screen:GameOverScreen_class = null
var game_over_leaving:bool = false
var select_screen:StageSelectScreen_class = null
var level_editor:LevelEditor_class = null
var editor_test_mode:bool = false
var select_leaving:bool = false

# Music streams (ASSETS/SOUND/MELODY) and the pause menu (PAUSE / EXIT).
var music:Music_class = null
var pause_menu:PauseMenu_class = null
var options_menu:OptionsMenu_class = null
var key_setup:KeySetup_class = null
var help_window:HelpWindow_class = null
# True when OPTIONS was opened from the pause menu; BACK must return
# there instead of to the main menu.
var options_from_pause:bool = false
# Guards the same-frame double-consumption of the START key: opening the
# pause menu and resuming with one press would otherwise re-open the
# menu in the very next _process pass of Controls_HUD.
var pause_input_lock:float = 0.0
var pause_leaving:bool = false

var GRID:Array[PackedInt32Array] = []
# Immutable navigation terrain: dug holes and trapped bots must not change it.
var PATH_GRID:Array[PackedInt32Array] = []
var GOLD_GRID:Array[PackedInt32Array] = []

# Playtest tune (level-16 gold run): 160 frames base, +20% was not enough
# to drop through the dug hole, grab the gold row and climb back out;
# +60% from the base matches the emulator's comfortable timings.
@export var hole_open_seconds:float = 256.0 / 60.0
var HOLES_ARR:Array[Hole_delay_counter_class] = []
# Bricks remain solid until the dissolve animation has finished.
var dissolving_holes:Dictionary = {}

# Every hidden ladder marker stays neutral until the last gold is collected.
var exit_hidden_cells:Array[Vector2i] = []
var exit_columns:Array[int] = []
var exit_reveal_cells:Array[Vector2i] = []
var exit_revealing:bool = false
var exit_ready:bool = false
var level_completed:bool = false
var exit_reveal_index:int = 0
var exit_reveal_timer:float = 0.0
@export var exit_ladder_step_seconds:float = 0.08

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
	load_hiscore()
	gameplay_active = false
	Stage_TILES.show()
	var intermission_layer:TileMapLayer = CAM_link.get_node("intermission_stage")
	intermission_layer.hide()
	sparkles = GoldSparkles.new()
	sparkles.name = "GoldSparkles"
	CAM_link.add_child(sparkles)
	level_library.refresh()
	if not level_library.level_numbers.is_empty():
		LEVEL = level_library.level_numbers[0]
		install_level(LEVEL)
	else:
		push_warning("No valid imported levels; using the editor room")
	for cell:Vector2i in Stage_TILES.get_used_cells():
		original_level_cells[cell] = [Stage_TILES.get_cell_source_id(cell), Stage_TILES.get_cell_atlas_coords(cell), Stage_TILES.get_cell_alternative_tile(cell)]
	level_objects = Node2D.new()
	level_objects.name = "LevelObjects"
	CAM_link.add_child(level_objects)
	transition_rect = ColorRect.new()
	transition_rect.name = "TransitionFade"
	# Start transparent: the black fade must not cover the main menu.
	transition_rect.color = Color(0, 0, 0, 0)
	transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_rect.z_as_relative = false
	transition_rect.z_index = 4096
	get_parent().call_deferred("add_child", transition_rect)
	transition_rect.call_deferred("set_anchors_and_offsets_preset", Control.PRESET_FULL_RECT)
	room_fade = ColorRect.new()
	room_fade.name = "RoomFade"
	room_fade.color = Color(0, 0, 0, 0)
	room_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_fade.z_as_relative = false
	room_fade.z_index = ROOM_FADE_Z
	get_parent().call_deferred("add_child", room_fade)
	room_fade.call_deferred("set_anchors_and_offsets_preset", Control.PRESET_FULL_RECT)
	
	# tile Names~
	Tile_names = G.Tile.keys()
	State_names = Character_class.States.keys()
	
	Game_Window.clip_contents = true
	
	GOLD_TOTAL = 0
	BOT_TOTAL = 0
	
	# Detect and normalize the original TileMap room before allocating grids.
	if not configure_room():
		push_error("Level has no valid concrete U-shaped room boundary")
		set_process(false)
		return
	Init_Stage()
	PATH_GRID.clear()
	for row:PackedInt32Array in GRID:
		PATH_GRID.append(row.duplicate())
	# The concealed exit does not become a ladder until it is revealed.
	for row in G.Rows:
		for column in G.Columns:
			if row < visible_top_row:
				PATH_GRID[row][column] = G.Tile.SOLID
			elif PATH_GRID[row][column] == G.Tile.WIN_LADDER:
				PATH_GRID[row][column] = G.EMPTY_CELL
	
	G.GAME.update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)
	if CAM_link.is_node_ready():
		CAM_link.configure_room_bounds()
		CAM_link.start_position()
	if GOLD_TOTAL == 0 and not exit_hidden_cells.is_empty():
		Operate_with_WIN_LADDER()
	menu = MainMenu_class.new()
	Game_Window.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.start_requested.connect(start_game_from_menu)
	menu.options_requested.connect(on_menu_options)
	menu.editor_requested.connect(open_editor)
	menu.world_requested.connect(open_world_menu)
	menu_active = true
	set_game_layers_visible(false)
	music = Music_class.new()
	music.name = "Music"
	add_child(music)
	music.jingle_finished.connect(_on_music_jingle_finished)
	pause_menu = PauseMenu_class.new()
	pause_menu.name = "PauseMenu"
	Game_Window.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.resume_requested.connect(on_pause_resume)
	pause_menu.exit_requested.connect(on_pause_exit)
	pause_menu.options_requested.connect(on_pause_options)
	options_menu = OptionsMenu_class.new()
	options_menu.name = "OptionsMenu"
	Game_Window.add_child(options_menu)
	options_menu.back_requested.connect(on_options_back)
	options_menu.controls_requested.connect(on_options_controls)
	options_menu.help_requested.connect(on_options_help)
	key_setup = KeySetup_class.new()
	key_setup.name = "KeySetup"
	Game_Window.add_child(key_setup)
	key_setup.finished.connect(on_key_setup_finished)
	help_window = HelpWindow_class.new()
	help_window.name = "HelpWindow"
	Game_Window.add_child(help_window)
	help_window.back_requested.connect(on_help_back)
	# World mode overlays: hidden until LODE RUNNER WORLD is chosen.
	world_menu = WorldMenu_class.new()
	world_menu.name = "WorldMenu"
	Game_Window.add_child(world_menu)
	world_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_menu.continue_requested.connect(on_world_continue)
	world_menu.new_game_requested.connect(on_world_new_game)
	world_menu.back_requested.connect(on_world_menu_back)
	world_hud = WorldHud_class.new()
	world_hud.name = "WorldHud"
	Game_Window.add_child(world_hud)
	world_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_hud.save_confirmed.connect(on_world_save_confirmed)
	world_hud.save_cancelled.connect(on_world_save_cancelled)
	world_hud.hide()
	# The metroid pause screen replaces the classic PAUSE/OPTIONS/EXIT menu
	# while the world mode runs.
	world_pause = WorldPauseMenu_class.new()
	world_pause.name = "WorldPause"
	Game_Window.add_child(world_pause)
	world_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_pause.resume_requested.connect(on_world_pause_resume)
	world_pause.options_requested.connect(on_world_pause_options)
	world_pause.editor_requested.connect(on_world_pause_editor)
	world_pause.weapon_chosen.connect(on_world_pause_weapon)
	world_pause.exit_requested.connect(on_world_pause_exit)
	world_pause.hide()
	# The pickup window lives above the pause screen: a found gun has to be
	# acknowledged before anything else.
	item_window = ItemWindow_class.new()
	item_window.name = "ItemWindow"
	Game_Window.add_child(item_window)
	item_window.closed.connect(on_item_window_closed)
	music.play_menu()

func _process(delta: float) -> void:
	if pause_input_lock > 0.0:
		pause_input_lock -= delta
	if world_mode and gameplay_active:
		update_world_timers(delta)
		update_weapon_charges(delta)
	if not gameplay_active:
		return
	if check_hero_bot_collision():
		return
	if world_mode:
		update_block_glide()
		process_falling_blocks(delta)
		if update_world_room_state():
			return
	update_bonus_item()
	update_exit_ladder(delta)
	update_bot_path_pool(delta)
	resolve_bot_deadlocks()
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

# First reject non-neighbouring cells, then compare circle centers. Use a
# 13px contact distance, leaving a little visual overlap before a hit.
func hero_hits_bot(hero:Hero_class, bot:Bot_class) -> bool:
	if not is_instance_valid(hero) or not is_instance_valid(bot):
		return false
	if bot.state == Character_class.STATE_DIE or bot.state == Character_class.STATE_RESPAWN:
		return false
	# A bot still shaking inside its hole cannot capture the hero; only the
	# actual climb/step-out is dangerous.
	if bot.state == Character_class.STATE_TRAPPED:
		if bot.escape_phase == Bot_class.EscapePhase.WAIT or bot.escape_phase == Bot_class.EscapePhase.SHAKE:
			return false
	var hero_cell:Vector2i = cell_from_position(hero.position)
	var bot_cell:Vector2i = cell_from_position(bot.position)
	if absi(hero_cell.x - bot_cell.x) > 1 or absi(hero_cell.y - bot_cell.y) > 1:
		return false
	# Directly above the bot means standing or landing on its head - a
	# platform contact, never a capture.
	if hero_cell.x == bot_cell.x and hero_cell.y == bot_cell.y - 1:
		return false
	var contact_distance:float = float(G.Box_W - 3)
	return hero.position.distance_squared_to(bot.position) <= contact_distance * contact_distance

func check_hero_bot_collision() -> bool:
	if not gameplay_active or flow_busy or level_completed or not is_instance_valid(Player_link):
		return false
	# Walking into a fresh room must not be a death sentence: the guards
	# are still asleep for a moment after the doorway.
	if world_mode and entry_grace > 0.0:
		return false
	for bot:Bot_class in BOTS_ARR:
		# A blinking ghost is not there to be hit: the hero walks through him.
		if bot.ice_seconds > 0.0:
			continue
		if hero_hits_bot(Player_link, bot):
			begin_hero_death()
			return true
	return false

func begin_hero_death() -> void:
	if flow_busy or not gameplay_active or level_completed or not is_instance_valid(Player_link):
		return
	flow_busy = true
	gameplay_active = false
	music.stop_observe()
	music.play_jingle(Music_class.Track.LOST_LIFE)
	# A test run is training - the life is not spent. The world mode has no
	# lives at all: a death rolls back to the last save room.
	if not editor_test_mode and not world_mode:
		LIVES = maxi(LIVES - 1, 0)
		update_hud(LIVES, Player_link.GOLD_collected, GOLD_TOTAL, BOT_TOTAL)
	Player_link.begin_death()

func update_bot_path_pool(delta:float) -> void:
	if not is_instance_valid(Player_link) or BOTS_ARR.is_empty() or PATH_GRID.is_empty():
		return
	# Refresh the shared field immediately on a cell change. Individual
	# routes are diagnostic only and may be refreshed round-robin.
	var goal:Vector2i = bot_pathfinder.player_goal(self, Player_link)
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

# A faller owns its current physical cell and may claim the next free cell
# below before an unrelated walker enters it. Existing occupants/claims may
# leave first; we never steal a reservation from a bot already on its way.
func falling_priority_blocks_step(bot:Bot_class, target:Vector2i) -> bool:
	if cell_from_position(bot.position) == target:
		return false
	for faller:Bot_class in BOTS_ARR:
		if not is_instance_valid(faller) or faller == bot or faller.state != Character_class.STATE_FALLING:
			continue
		var current:Vector2i = cell_from_position(faller.position)
		if target == current:
			bot.waiting_on = faller
			return true
		if target != current + Vector2i.DOWN or target.y >= G.Rows:
			continue
		if GRID[target.y][target.x] == G.Tile.BRICKS or GRID[target.y][target.x] == G.Tile.SOLID or trapped_bot_at(target):
			continue
		if bot_step_claims.has(target) and bot_step_claims[target] != faller:
			continue
		var occupied:bool = false
		for other:Bot_class in BOTS_ARR:
			if is_instance_valid(other) and other != faller and other.state != Character_class.STATE_DIE and other.state != Character_class.STATE_RESPAWN and cell_from_position(other.position) == target:
				occupied = true
				break
		if not occupied:
			bot.waiting_on = faller
			return true
	return false

func request_bot_step(bot:Bot_class, target:Vector2i) -> bool:
	if bot_step_requests.get(bot, Vector2i(-1, -1)) != target:
		clear_bot_step(bot)
		if not bot_step_queues.has(target):
			bot_step_queues[target] = []
		bot_step_queues[target].append(bot)
		bot_step_requests[bot] = target
	var queue:Array = bot_step_queues[target]
	if queue.is_empty() or queue[0] != bot:
		bot.waiting_on = queue[0] if not queue.is_empty() else null
		return false
	if bot_step_claims.has(target) and bot_step_claims[target] != bot:
		bot.waiting_on = bot_step_claims[target]
		return false
	if falling_priority_blocks_step(bot, target):
		return false
	var target_center:Vector2 = get_position_from_GRID_indexes(target)
	for other:Bot_class in BOTS_ARR:
		if not is_instance_valid(other) or other == bot or other.state == Character_class.STATE_DIE or other.state == Character_class.STATE_RESPAWN:
			continue
		if absf(other.position.x - target_center.x) < G.BOT_COLLISION_SIZE and absf(other.position.y - target_center.y) < G.BOT_COLLISION_SIZE:
			bot.waiting_on = other
			return false
	bot_step_claims[target] = bot
	bot.waiting_on = null
	return true

# The reservation queue and the cell claims are our own addition - the
# original engine has none. A guard that has stood far too long may therefore
# step through them: the target is cleared of foreign claims and queue
# entries and handed to the caller. Bodies are checked by the caller, so two
# guards can never be pushed into the same cell.
func steal_bot_step(bot:Bot_class, target:Vector2i) -> bool:
	bot_step_claims.erase(target)
	if bot_step_queues.has(target):
		bot_step_queues[target].erase(bot)
		if bot_step_queues[target].is_empty():
			bot_step_queues.erase(target)
	bot_step_requests[bot] = target
	bot_step_claims[target] = bot
	bot.waiting_on = null
	return true

# True while a bot is parked on another bot (or on its reservation).
func bot_waiting(bot:Bot_class) -> bool:
	if not is_instance_valid(bot) or not is_instance_valid(bot.waiting_on):
		return false
	if bot.waiting_on == bot:
		bot.waiting_on = null
		return false
	return true

# Simple wait-for-graph resolver: when bots wait on each other in a circle,
# the one closest to the hero keeps its route and the others yield - drop
# their reservations and step aside / detour back onto the chase path.
func resolve_bot_deadlocks() -> void:
	var visited:Dictionary = {}
	for bot:Bot_class in BOTS_ARR:
		if visited.has(bot) or not is_instance_valid(bot) or not bot_waiting(bot):
			continue
		var chain:Array[Bot_class] = []
		var seen:Dictionary = {}
		var cursor:Bot_class = bot
		while is_instance_valid(cursor) and bot_waiting(cursor) and not seen.has(cursor):
			seen[cursor] = chain.size()
			chain.append(cursor)
			cursor = cursor.waiting_on
		for done:Bot_class in chain:
			visited[done] = true
		if not is_instance_valid(cursor) or not seen.has(cursor):
			continue
		var start:int = int(seen[cursor])
		if chain.size() - start < 2:
			continue
		var winner:Bot_class = chain[start]
		for index:int in range(start, chain.size()):
			if chain[index].chase_priority(winner) < 0:
				winner = chain[index]
		for index:int in range(start, chain.size()):
			if chain[index] != winner:
				chain[index].yield_to(winner)

# ---- level editor (EDITOR MODE in the main menu) ----

func open_editor() -> void:
	if flow_busy or select_leaving or is_instance_valid(level_editor):
		return
	flow_busy = true
	# The menu melody winds down to zero first; then the screen darkens
	# and the editor opens. No melody behind the tile grid - only the
	# room's bass, exactly like the game room.
	await music.fade_out_menu()
	await fade_to(1.0)
	if is_instance_valid(sparkles):
		sparkles.set_starfield(false)
	if is_instance_valid(menu):
		menu.hide()
	menu_active = false
	level_editor = LevelEditor_class.new()
	level_editor.name = "LevelEditor"
	Game_Window.add_child(level_editor)
	level_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_editor.closed.connect(close_editor)
	level_editor.test_requested.connect(editor_start_test)
	level_editor.world_test_requested.connect(editor_world_test)
	level_editor.test_exited.connect(editor_end_test)
	level_editor.open()
	music.play_observe()
	await fade_to(0.0)
	flow_busy = false

func close_editor() -> void:
	if flow_busy or not is_instance_valid(level_editor):
		return
	flow_busy = true
	await fade_to(1.0)
	level_editor.queue_free()
	level_editor = null
	editor_test_mode = false
	set_game_layers_visible(false)
	if is_instance_valid(sparkles):
		sparkles.set_starfield(false)
	# Restart the menu melody under the black fade so it never cuts
	# mid-tune; the same START press must not confirm a menu item.
	music.stop_observe()
	music.play_menu()
	menu_active = true
	if is_instance_valid(menu):
		menu.refresh_hiscore()
		menu.show()
		menu.input_lock = 0.2
	await fade_to(0.0)
	flow_busy = false

# TEST STAGE: run the edited map as the game, without the level intro.
# START over the running test opens the editor's CONTINUE / BACK window.
# WORLD EDITOR -> TEST ROOM: play the room with its doorways.
func editor_world_test(room_id:String) -> void:
	if flow_busy or not is_instance_valid(level_editor):
		return
	start_world_sandbox(room_id)

func editor_start_test(level_data:Dictionary) -> void:
	if flow_busy or not is_instance_valid(level_editor):
		return
	flow_busy = true
	editor_test_mode = true
	await fade_to(1.0)
	level_editor.hide()
	install_level_data(level_data)
	rebuild_level()
	set_game_layers_visible(true)
	CAM_link.configure_room_bounds()
	music.stop_menu()
	if is_instance_valid(Player_link):
		CAM_link.start_position()
		music.play_observe()
	else:
		CAM_link.position = Vector2(CAM_link.L_bound, CAM_link.T_bound)
	gameplay_active = true
	await fade_to(0.0)
	flow_busy = false

# Back to the editor's STAGE window - from the test window's BACK, from a
# level clear or from the hero's death. A test run is training only: no
# score, no lives spent, and it never leaks into the normal game flow.
func editor_end_test() -> void:
	if not is_instance_valid(level_editor) or not editor_test_mode:
		return
	flow_busy = true
	gameplay_active = false
	editor_test_mode = false
	# The room's bass keeps playing: the editor runs the same background
	# as the game room, so a test simply continues it.
	await fade_to(1.0)
	level_objects.hide()
	level_editor.render_room()
	level_editor._show_window(LevelEditor_class.Win.STAGE)
	level_editor.show()
	await fade_to(0.0)
	flow_busy = false

# The pause key opens the pause menu (PAUSE / OPTIONS / EXIT); START
# applies the focused item. EXIT returns to the main menu. The input lock
# stops the same START press from re-opening the menu in the frame it
# resumes the game.
func open_pause_menu() -> void:
	if editor_test_mode and is_instance_valid(level_editor):
		level_editor.open_test_window()
		return
	if menu_active or flow_busy or get_tree().paused or pause_input_lock > 0.0:
		return
	if world_mode:
		open_world_pause()
		return
	get_tree().paused = true
	# Effects belong to the live game: falling and shot sounds freeze with
	# it and continue from the same sample on resume.
	music.pause_all_sfx()
	if is_instance_valid(pause_menu):
		pause_menu.open()

func on_pause_resume() -> void:
	get_tree().paused = false
	music.resume_all_sfx()
	pause_input_lock = 0.2
	if is_instance_valid(pause_menu):
		pause_menu.hide()

func on_pause_exit() -> void:
	if menu_active or pause_leaving:
		return
	pause_leaving = true
	get_tree().paused = false
	# Leaving through EXIT must not leave the effects frozen for the next run.
	music.resume_all_sfx()
	if is_instance_valid(pause_menu):
		pause_menu.hide()
	if is_instance_valid(options_menu):
		options_menu.hide()
	gameplay_active = false
	if world_mode:
		await leave_world_to_menu()
		pause_leaving = false
		return
	# Leaving early still counts the run: the same bonus a level clear
	# would award, so a beaten record shows up in the menu at once.
	if is_instance_valid(Player_link):
		add_score((Player_link.GOLD_collected + BOT_TOTAL) * 100)
	await fade_to(1.0)
	music.stop_observe()
	set_game_layers_visible(false)
	if is_instance_valid(menu):
		menu.refresh_hiscore()
		menu.show()
	menu_active = true
	music.play_menu()
	await fade_to(0.0)
	pause_leaving = false
	flow_busy = false

# OPTIONS from the pause menu: swap the pause menu for the options
# overlay; BACK returns to the pause menu.
func on_pause_options() -> void:
	if is_instance_valid(pause_menu):
		pause_menu.hide()
	options_from_pause = true
	if is_instance_valid(options_menu):
		options_menu.open()

# OPTIONS from the main menu; BACK returns to the main menu.
func on_menu_options() -> void:
	options_from_pause = false
	if is_instance_valid(options_menu):
		options_menu.open()

func on_options_back() -> void:
	if is_instance_valid(options_menu):
		options_menu.hide()
	if options_from_pause:
		if world_mode and is_instance_valid(world_pause):
			world_pause.open(world, world_map_rooms)
		elif is_instance_valid(pause_menu):
			pause_menu.open()
	elif is_instance_valid(menu):
		# The same START press that leaves the overlay must not confirm
		# a main menu item in the very same frame.
		menu.input_lock = 0.2

# CONTROLS from the options: the key setup clone floats over the still
# visible options window; its input is quiet while the modal runs.
func on_options_controls() -> void:
	if is_instance_valid(options_menu):
		options_menu.modal = true
	if is_instance_valid(key_setup):
		key_setup.open()

# HELP from the options: the dark list of actions and their keys.
func on_options_help() -> void:
	if is_instance_valid(options_menu):
		options_menu.modal = true
	if is_instance_valid(help_window):
		help_window.open()

# The key setup always closes the whole options overlay and lands on the
# menu it was opened from - the pause menu during a run.
func on_key_setup_finished() -> void:
	on_options_back()

func on_help_back() -> void:
	if is_instance_valid(help_window):
		help_window.hide()
	if is_instance_valid(options_menu):
		options_menu.modal = false
		# The same START press that leaves the list must not pick a row.
		options_menu.input_lock = 0.2

# ALL_GOLD_GET holds the room theme; it restarts from the beginning when
# the jingle is over and the game is still running.
func _on_music_jingle_finished(track:int) -> void:
	if track == Music_class.Track.ALL_GOLD_GET and gameplay_active and not level_completed:
		music.play_observe()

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

# A live bot whose body fills the cell: its head is a one-way platform
# any character can stand and run on, even while the bot is falling.
# `except` skips the requester itself.
func bot_head_at(cell:Vector2i, except:Character_class = null) -> Bot_class:
	for bot:Bot_class in BOTS_ARR:
		if bot == except or not is_instance_valid(bot) or bot.state == Character_class.STATE_DIE or bot.state == Character_class.STATE_RESPAWN:
			continue
		if cell_from_position(bot.position) == cell:
			return bot
	return null

func bot_stands_on_brick(cell:Vector2i) -> bool:
	# The bot's center must actually be in the cell above the brick.
	var above:Vector2i = cell + Vector2i.UP
	for bot:Bot_class in BOTS_ARR:
		if is_instance_valid(bot) and bot.state != Character_class.STATE_DIE and bot.state != Character_class.STATE_RESPAWN:
			if cell_from_position(bot.position) == above:
				return true
	return false


# Screenshots contain only the 28x14 playfield. Add the concrete U and one
# hidden headroom row without modifying the saved level data.
func install_level(number:int) -> bool:
	return install_level_data(level_library.load_level(number))

# Place a level dictionary (any source: file or the editor's memory) into
# the room tile map and snapshot the original cells for rebuild_level.
func install_level_data(data:Dictionary) -> bool:
	if data.is_empty():
		return false
	var width:int = int(data.width)
	var height:int = int(data.height)
	Stage_TILES.clear()
	for row:int in range(-1, height + 1):
		Stage_TILES.set_cell(Vector2i(0, row), 0, Vector2i(G.Tile.SOLID, 0))
		Stage_TILES.set_cell(Vector2i(width + 1, row), 0, Vector2i(G.Tile.SOLID, 0))
	for column:int in range(1, width + 1):
		Stage_TILES.set_cell(Vector2i(column, height), 0, Vector2i(G.Tile.SOLID, 0))
	for row:int in height:
		for column:int in width:
			var tile:int = int(data.tiles[row][column])
			if tile != G.EMPTY_CELL:
				Stage_TILES.set_cell(Vector2i(column + 1, row), 0, Vector2i(tile, 0))
	original_level_cells.clear()
	for cell:Vector2i in Stage_TILES.get_used_cells():
		original_level_cells[cell] = [Stage_TILES.get_cell_source_id(cell), Stage_TILES.get_cell_atlas_coords(cell), Stage_TILES.get_cell_alternative_tile(cell)]
	return true

# Find the largest concrete U in the original TileMap coordinates.
func find_room_bounds(solids:Dictionary) -> Rect2i:
	var best:Rect2i = Rect2i()
	var best_area:int = 0
	for cell:Vector2i in solids:
		if solids.has(cell + Vector2i.LEFT):
			continue
		var right:int = cell.x
		while solids.has(Vector2i(right + 1, cell.y)):
			right += 1
		if right - cell.x < 2:
			continue
		var top:int = cell.y
		while solids.has(Vector2i(cell.x, top - 1)) and solids.has(Vector2i(right, top - 1)):
			top -= 1
		var width:int = right - cell.x + 1
		var height:int = cell.y - top + 1
		var area:int = width * height
		if height >= 2 and area > best_area:
			best = Rect2i(cell.x, top, width, height)
			best_area = area
	return best

func configure_room() -> bool:
	var solids:Dictionary = {}
	for cell:Vector2i in Stage_TILES.get_used_cells():
		if Stage_TILES.get_cell_atlas_coords(cell).x == G.Tile.SOLID:
			solids[cell] = true
	var bounds:Rect2i = find_room_bounds(solids)
	if bounds.size.x < 3 or bounds.size.y < 2:
		return false
	room_origin = bounds.position
	room_size = bounds.size
	G.Columns = room_size.x
	G.Rows = room_size.y
	# All actors and grids use room-local coordinates; TileMap editing keeps
	# the original coordinates, including non-zero or negative origins.
	Stage_TILES.position = -Vector2(room_origin * G.Box_W)
	return true

func erase_room_cell(cell:Vector2i) -> void:
	Stage_TILES.erase_cell(cell + room_origin)

func set_room_cell(cell:Vector2i, atlas:Vector2i) -> void:
	Stage_TILES.set_cell(cell + room_origin, 0, atlas)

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
	
	for source_cell:Vector2i in Used_CELLS:
		var CELL_Index_vec:Vector2i = source_cell - room_origin
		if CELL_Index_vec.x < 0 or CELL_Index_vec.x >= G.Columns or CELL_Index_vec.y < 0 or CELL_Index_vec.y >= G.Rows:
			continue
		CELL_atlas_coord = Stage_TILES.get_cell_atlas_coords(source_cell)
		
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
				
				erase_room_cell(CELL_Index_vec)
				
			G.Tile.LADDER:
				var Ladder_object:Object_class = create_Object(CELL_Index_vec)
				Ladder_object.Body.play("ladder")
				
				erase_room_cell(CELL_Index_vec)
				
			G.Tile.WIN_LADDER:
				exit_hidden_cells.append(CELL_Index_vec)
				# Each editor marker is empty until the exit is revealed.
				GRID[CELL_Index_vec.y][CELL_Index_vec.x] = G.EMPTY_CELL
				erase_room_cell(CELL_Index_vec)
		
	# The old editor-only room used one bottom marker as shorthand for a
	# vertical exit. Screenshot/imported levels store every rung explicitly.
	if level_library.level_numbers.is_empty() and exit_hidden_cells.size() == 1:
		var legacy:Vector2i = exit_hidden_cells[0]
		for row:int in range(legacy.y - 1, visible_top_row - 1, -1):
			var tile:int = GRID[row][legacy.x]
			if tile == G.Tile.BRICKS or tile == G.Tile.SOLID:
				break
			if tile != G.Tile.LADDER:
				exit_hidden_cells.append(Vector2i(legacy.x, row))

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
	if is_instance_valid(pixel_font):
		pixel_font.set_text(text, Color.WHITE)

# The menu and full-screen overlays show only their own layer: room,
# characters, gold, HUD, sparkles and touch controls stay hidden.
func set_game_layers_visible(shown:bool) -> void:
	if shown:
		Stage_TILES.show()
		level_objects.show()
		pixel_font.show()
	else:
		Stage_TILES.hide()
		level_objects.hide()
		pixel_font.hide()
	if is_instance_valid(sparkles):
		# The sparkle server draws by its own checks (sources and
		# emitters must be visible in tree), so it can stay alive over
		# hidden gameplay layers - the star field needs that. Dropping
		# the layers just stops the server cold.
		if not shown and not sparkles.starfield:
			sparkles.clear_sparks()
	# The touch buttons overlay stays hidden everywhere for now.
	if is_instance_valid(CAM_link) and is_instance_valid(CAM_link.CONTROLS):
		CAM_link.CONTROLS.visible = false

static func score_text(value:int) -> String:
	return str(value).pad_zeros(9)

# Shared bottom score block: two lines raised one line above the bottom
# edge so every overlay uses identical margins.
func make_score_footer() -> PixelFont:
	var footer:PixelFont = PixelFont.new()
	footer.name = "ScoreFooter"
	footer.char_size = Vector2(10, 10)
	footer.spacing = -1
	footer.vertical_alignment = 1
	footer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.z_as_relative = false
	footer.z_index = 4080
	footer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	footer.offset_bottom = -11.0
	return footer

func score_footer_text() -> String:
	return "SCORE %s\nHI-SCORE %s" % [score_text(SCORE), score_text(HI_SCORE)]

func load_hiscore() -> void:
	var cfg:ConfigFile = ConfigFile.new()
	if cfg.load(HISCORE_PATH) == OK:
		HI_SCORE = int(cfg.get_value("score", "value", 0))

func save_hiscore() -> void:
	var cfg:ConfigFile = ConfigFile.new()
	cfg.set_value("score", "value", HI_SCORE)
	cfg.save(HISCORE_PATH)

func add_score(amount:int) -> void:
	SCORE += amount
	if SCORE > HI_SCORE:
		HI_SCORE = SCORE
		hiscore_beaten = true
		save_hiscore()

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

func create_Player_Character(param_Index_vec:Vector2i, erase_cell:bool = true) -> void:
	hero_spawn_index = param_Index_vec
	# A classic stage digs the hero marker out of the frame; a world room
	# spawns him on a doorway cell that is already empty, and must not have
	# its wall eaten by the spawn.
	if erase_cell:
		erase_room_cell(param_Index_vec)
	prints("# create_Player_Character~ param_Index_vec: ", param_Index_vec)
	Player_link = G.Player_SRC.instantiate()
	Player_link.position = get_position_from_GRID_indexes(param_Index_vec)
	
	Player_link.setup(Player_link.position.x, Player_link.position.y, param_Index_vec.x, param_Index_vec.y)
	#Character_class.set_x_and_y_position(Player_link, Player_link.position.x, Player_link.position.y)
	#Player_link.Body.play("walk_floor")
	gameplay_container().add_child(Player_link)
	
	#G.Observe_Target = Player_link
	
	G.Player = Player_link # transfer player link to global

func create_BOT_Character(param_Index_vec:Vector2i) -> void:
	erase_room_cell(param_Index_vec)
	
	var BOT_link:Bot_class = G.BOT_SRC.instantiate()
	BOT_link.position = get_position_from_GRID_indexes(param_Index_vec)
	
	G.Observe_Target = BOT_link
	
	BOT_link.setup(BOT_link.position.x, BOT_link.position.y, param_Index_vec.x, param_Index_vec.y)
	#BOT_link.Body.play("walk_floor")
	gameplay_container().add_child(BOT_link)
	
	BOTS_ARR.push_back(BOT_link)

func create_Object(param_Index_vec:Vector2i) -> Object_class:
	erase_room_cell(param_Index_vec)
	
	var Object_link:Object_class = G.Object_SRC.instantiate()
	Object_link.position = get_position_from_GRID_indexes(param_Index_vec)
	gameplay_container().add_child(Object_link)
	
	return Object_link

func GOLD_create(param_Index_vec:Vector2i, param_home:Vector2i = Vector2i(-1, -1)) -> void:
	# Unlike level markers, dropped gold must not erase a ladder, tube or
	# other terrain from the TileMap beneath it.
	var gold_object:Object_class = G.Object_SRC.instantiate()
	gold_object.gold_home = param_Index_vec if param_home == Vector2i(-1, -1) else param_home
	gold_object.position = get_position_from_GRID_indexes(param_Index_vec)
	gameplay_container().add_child(gold_object)
	gold_object.Body.play("gold")
	GOLD_ARR.push_back(gold_object)
	if is_instance_valid(sparkles):
		sparkles.register_source(gold_object)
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
	gameplay_container().add_child(effect)
	effect.Body.play("gold_get")

	if param_Character.playable:
		var hero:Hero_class = param_Character as Hero_class
		hero.GOLD_collected += 1
		G.GAME.music.play_sfx("get_gold")
		if world_mode and is_instance_valid(world):
			# The pile is gone from the world for good - its home cell is
			# what the save file remembers.
			var home_cell:Vector2i = gold_object.gold_home
			if home_cell == Vector2i(-1, -1):
				home_cell = param_Index_vec
			world.collect(room_id, home_cell)
			world.at = Vector2i(Player_link.xi, Player_link.yi)
			update_world_hud()
			return
		if hero.GOLD_collected == GOLD_TOTAL:
			Operate_with_WIN_LADDER()
		update_hud(LIVES, hero.GOLD_collected, GOLD_TOTAL, BOT_TOTAL)
	else:
		var bot_pickup:Bot_class = param_Character as Bot_class
		bot_pickup.gold_pocket = 1
		bot_pickup.gold_home_cell = gold_object.gold_home
		# The original seeds GUARD_GOLD_TIMER = 0xFF - (tick phase mod 29):
		# 1..29 cell transitions of carrying before the first drop attempt.
		bot_pickup.gold_carry_steps = randi_range(1, 29)
		bot_pickup.gold_last_cell = param_Index_vec

func Make_Hole_in_the_floor(param_Index_vec:Vector2i) -> bool:
	if dissolving_holes.has(param_Index_vec) or bot_stands_on_brick(param_Index_vec):
		return false
	var hole:Object_class = G.Object_SRC.instantiate()
	hole._init(true)
	hole.position = get_position_from_GRID_indexes(param_Index_vec)
	gameplay_container().add_child(hole)
	dissolving_holes[param_Index_vec] = hole
	hole.object_destroyed.connect(finish_dissolving_hole.bind(param_Index_vec, hole))
	erase_room_cell(param_Index_vec)
	hole.Body.play("bricks_dissolve")

	var effect:Object_class = G.Object_SRC.instantiate()
	effect._init(true)
	effect.position = hole.position - Vector2(0, G.Box_W)
	gameplay_container().add_child(effect)
	effect.Body.play(Effects_ARR[randi_range(0, 2)])
	return true

func finish_dissolving_hole(cell:Vector2i, hole:Object_class) -> void:
	dissolving_holes.erase(cell)
	# Terrain changed - rebuild the chase field so bots see the new
	# passage (or the restored floor) at once.
	bot_pathfinder.distances.clear()
	if hole.Body.speed_scale < 0.0:
		set_room_cell(cell, Vector2i(G.Tile.BRICKS, 0))
		return
	GRID[cell.y][cell.x] = G.Tile.TRAP
	# TRAP is logical terrain only: the open hole must show the black room.
	erase_room_cell(cell)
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
	gameplay_container().add_child(Regen_Hole_Object)
	Regen_Hole_Object.Body.play("bricks_regen")
	Regen_Hole_Object.object_destroyed.connect(build_Bricks_in_the_floor.bind(param_Index_vec))

func build_Bricks_in_the_floor(param_Index_vec:Vector2i) -> void:
	erase_room_cell(param_Index_vec)
	GRID[param_Index_vec.y][param_Index_vec.x] = G.Tile.BRICKS
	set_room_cell(param_Index_vec, Vector2i(G.Tile.BRICKS, 0))

	# During escape xi/yi still refer to the original hole. Use the actual
	# center instead, including for bots that entered by another route. The
	# logical cell is checked too: on a frame boundary the sprite center can
	# read as the neighbouring cell while the body is already committed to
	# this one - that race left a live player stuck inside the brick.
	for bot:Bot_class in BOTS_ARR:
		if not is_instance_valid(bot) or bot.state == Character_class.STATE_DIE or bot.state == Character_class.STATE_RESPAWN:
			continue
		var embedded:bool = cell_from_position(bot.position) == param_Index_vec
		if not embedded and bot.state != Character_class.STATE_TRAPPED:
			embedded = Vector2i(bot.xi, bot.yi) == param_Index_vec
		if embedded:
			bot.enter_state(bot.STATE_DIE)
			bot.is_empty_cell = false

	# The completed brick, not the regeneration animation's earlier frames,
	# kills a hero whose center is still inside it.
	if is_instance_valid(Player_link) and (cell_from_position(Player_link.position) == param_Index_vec or Vector2i(Player_link.xi, Player_link.yi) == param_Index_vec):
		begin_hero_death()


func Operate_with_WIN_LADDER() -> void:
	if exit_revealing or exit_ready or exit_hidden_cells.is_empty():
		return
	exit_reveal_cells.clear()
	exit_columns.clear()
	# Reveal precisely the hidden tiles in the level, without filling gaps or
	# tunnelling through terrain in a multi-column / zigzag exit.
	for cell:Vector2i in exit_hidden_cells:
		if cell.x >= 0 and cell.x < G.Columns and cell.y >= visible_top_row and cell.y < G.Rows:
			exit_reveal_cells.append(cell)
	# Any ladder that reaches the visible ceiling gains exactly one hidden
	# headroom rung. This includes regular ladders connected to hidden ones.
	for column:int in range(1, G.Columns - 1):
		if GRID[visible_top_row][column] == G.Tile.LADDER or exit_hidden_cells.has(Vector2i(column, visible_top_row)):
			if GRID[0][column] == G.EMPTY_CELL:
				exit_columns.append(column)
				exit_reveal_cells.append(Vector2i(column, 0))
	if exit_columns.is_empty():
		push_warning("No revealed or regular ladder reaches the top of the room")
	exit_reveal_cells.sort_custom(func(a:Vector2i, b:Vector2i) -> bool:
		return a.y > b.y if a.y != b.y else a.x < b.x
	)
	spawn_bonus_item()
	# All piles are gone: the glint server now sheds sparse dust from the
	# hero himself - a small trail marks the way to the exit.
	if is_instance_valid(sparkles):
		sparkles.set_player_trail(Player_link)
		# The room is clear: a ring of glints bursts out of the hero and
		# keeps pulsing around him. It is the visual cue that the piles
		# are gone - readable with the music switched off - and it moves
		# with him on the way to the exit.
		sparkles.set_gold_burst(Player_link)
	victory_music_requested.emit()
	# ALL_GOLD_GET takes over; the room theme restarts from the beginning
	# when the jingle ends.
	music.stop_observe()
	music.play_jingle(Music_class.Track.ALL_GOLD_GET)
	exit_reveal_index = 0
	exit_reveal_timer = 0.0
	exit_revealing = true

# One random item from the collection appears on the floor at the exact
# point where the hero starts/respawns this stage.
func spawn_bonus_item() -> void:
	if is_instance_valid(bonus_item) or hero_spawn_index.x < 0 or hero_spawn_index.x >= G.Columns or hero_spawn_index.y < 0 or hero_spawn_index.y >= G.Rows:
		return
	var sprite:Sprite2D = Sprite2D.new()
	sprite.name = "BonusItem"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_as_relative = false
	sprite.z_index = 550
	var atlas:AtlasTexture = AtlasTexture.new()
	atlas.atlas = BONUS_ITEM_TEX
	bonus_frame = randi_range(0, BONUS_ITEM_FRAMES - 1)
	atlas.region = Rect2(bonus_frame * G.Box_W, 0, G.Box_W, G.Box_W)
	sprite.texture = atlas
	sprite.position = get_position_from_GRID_indexes(hero_spawn_index)
	gameplay_container().add_child(sprite)
	bonus_item = sprite

func update_bonus_item() -> void:
	if not is_instance_valid(bonus_item) or not is_instance_valid(Player_link):
		return
	if cell_from_position(Player_link.position) != hero_spawn_index:
		return
	var effect:Object_class = G.Object_SRC.instantiate()
	effect._init(true)
	effect.position = bonus_item.position
	gameplay_container().add_child(effect)
	effect.Body.play("gold_get")
	# The secret item is worth a gold pickup tune of its own moment.
	music.play_sfx("get_gold")
	bonus_item.queue_free()
	bonus_item = null
	bonus_collected = true
	# The fruit is worth one extra life, capped at 99.
	LIVES = mini(LIVES + 1, MAX_LIVES)
	update_hud(LIVES, Player_link.GOLD_collected, GOLD_TOTAL, BOT_TOTAL)

func update_exit_ladder(delta:float) -> void:
	if not exit_revealing:
		return
	exit_reveal_timer += delta
	var interval:float = maxf(exit_ladder_step_seconds, 0.001)
	while exit_revealing and exit_reveal_timer >= interval:
		exit_reveal_timer -= interval
		var cell:Vector2i = exit_reveal_cells[exit_reveal_index]
		var ladder:Object_class = G.Object_SRC.instantiate()
		ladder.position = get_position_from_GRID_indexes(cell)
		gameplay_container().add_child(ladder)
		ladder.Body.play("win_ladder")
		GRID[cell.y][cell.x] = G.Tile.LADDER
		# The off-screen headroom remains outside bot route planning.
		if cell.y >= visible_top_row:
			PATH_GRID[cell.y][cell.x] = G.Tile.LADDER
		bot_pathfinder.distances.clear()
		if is_instance_valid(Player_link) and Player_link.xi == cell.x and Player_link.yi == cell.y:
			Player_link.current_cell = G.Tile.LADDER
			Player_link.current_cell_value = G.cell_value_to_String(G.Tile.LADDER)
		for bot:Bot_class in BOTS_ARR:
			if is_instance_valid(bot) and bot.xi == cell.x and bot.yi == cell.y:
				bot.current_cell = G.Tile.LADDER
				bot.current_cell_value = G.cell_value_to_String(G.Tile.LADDER)
		exit_reveal_index += 1
		if exit_reveal_index >= exit_reveal_cells.size():
			exit_revealing = false
			exit_ready = true

func finish_level_exit() -> void:
	if level_completed:
		return
	level_completed = true
	if is_instance_valid(sparkles):
		sparkles.set_player_trail(null)
	# No melody yet: the room theme fades out with the screen darkening.
	# The victory melody is keyed to the screen events in start_intermission.
	music.fade_out_observe()
	level_exit_reached.emit(LEVEL)
	if is_inside_tree() and not flow_busy:
		call_deferred("start_intermission")


func gameplay_container() -> Node:
	return level_objects if is_instance_valid(level_objects) else G.CAM

# --- Skippable intros (level start / lost life) ----------------------
# "start - skip" fades in at the top right two seconds after the intro
# music starts. START fades the music out and makes every pending intro
# wait return at once, so the flow continues into its usual fade-to-black.
# The victory tally is never skippable: its melody plays out to the end.
var intro_hint:PixelFont = null
var intro_skipped:bool = false

func show_intro_hint() -> void:
	hide_intro_hint()
	intro_skipped = false
	var hint:PixelFont = PixelFont.new()
	hint.name = "IntroSkipHint"
	hint.char_size = Vector2(10, 10)
	hint.spacing = 0
	hint.line_spacing = 2
	hint.horizontal_alignment = 1
	hint.vertical_alignment = -1
	hint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.z_as_relative = false
	hint.z_index = 4080
	hint.modulate.a = 0.0
	Game_Window.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.offset_left = 0.0
	hint.offset_right = -10.0
	hint.offset_top = 10.0
	hint.offset_bottom = 28.0
	hint.set_text("start - skip", Color(0.8, 0.8, 0.8))
	intro_hint = hint
	# Invisible for the first two seconds of the music, then fades in.
	var fade:Tween = create_tween()
	fade.tween_interval(2.0)
	fade.tween_property(hint, "modulate:a", 1.0, 0.6)

func hide_intro_hint() -> void:
	if is_instance_valid(intro_hint):
		intro_hint.queue_free()
	intro_hint = null

func _intro_skip_pressed() -> bool:
	if intro_skipped:
		return true
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		intro_skipped = true
		music.skip_jingle()
		return true
	return false

# Like music.wait_jingle_end, but START ends the wait early. Polls per
# frame so a one-frame press can never slip through.
func wait_intro_jingle(fallback:float) -> void:
	if _intro_skip_pressed():
		return
	var elapsed:float = 0.0
	if music.is_jingle_playing():
		while music.is_jingle_playing() and elapsed < Music_class.WAIT_CAP_SECONDS:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			if _intro_skip_pressed():
				return
		return
	while elapsed < fallback:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if _intro_skip_pressed():
			return

# The silence gap between the death jingle and the level melody; the
# same START press skips it together with the melodies around it.
func wait_intro_gap() -> void:
	if _intro_skip_pressed():
		return
	var elapsed:float = 0.0
	while elapsed < Music_class.GAP_SECONDS:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if _intro_skip_pressed():
			return

# Fade the room only: the hero is lifted over this sheet, so he walks on
# through the black while the room behind him dissolves.
func room_fade_to(alpha:float) -> void:
	if not is_instance_valid(room_fade):
		return
	var tween:Tween = create_tween()
	tween.tween_property(room_fade, "color:a", alpha, ROOM_FADE_SECONDS)
	await tween.finished

# The sheet must never outlive the world: a black rect left at alpha 1
# would cover the main menu after the mode is dropped.
func reset_room_fade() -> void:
	if is_instance_valid(room_fade):
		room_fade.color.a = 0.0
	if is_instance_valid(Player_link):
		Player_link.z_as_relative = true
		Player_link.z_index = 0

func set_hero_above_room_fade(above:bool) -> void:
	if not is_instance_valid(Player_link):
		return
	Player_link.z_as_relative = not above
	Player_link.z_index = ROOM_FADE_Z + 4 if above else 0

func fade_to(alpha:float) -> void:
	var tween:Tween = create_tween()
	tween.tween_property(transition_rect, "color:a", alpha, 0.45)
	await tween.finished

# Alt+Enter toggles fullscreen anywhere in the game.
func _unhandled_input(event:InputEvent) -> void:
	var key:InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.alt_pressed and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		toggle_fullscreen()

func toggle_fullscreen() -> void:
	var mode:int = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

# START GAME on the menu: open the interactive stage select. The menu
# itself is only a visibility-toggled layer of the same scene.
func start_game_from_menu() -> void:
	if not menu_active:
		return
	menu_active = false
	if is_instance_valid(menu):
		menu.hide()
	SCORE = 0
	hiscore_beaten = false
	LIVES = START_LIVES
	update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)
	music.stop_menu()
	await fade_to(1.0)
	start_level_select()

# NES Tanks style: the stage intro stays up; up/down change the level,
# START begins the game. Nothing launches automatically from here.
func start_level_select() -> void:
	flow_busy = true
	gameplay_active = false
	set_game_layers_visible(false)
	select_screen = StageSelectScreen_class.new()
	select_screen.name = "StageSelect"
	Game_Window.add_child(select_screen)
	select_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	select_screen.setup(LEVEL, score_footer_text())
	select_screen.change_requested.connect(on_select_level_change)
	select_screen.start_requested.connect(on_select_level_start)
	# The star field is the background of the level select; it is
	# already flying when the fade reveals the screen.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(true)
	await fade_to(0.0)

func on_select_level_change(step:int) -> void:
	if not is_instance_valid(select_screen) or level_library.level_numbers.is_empty() or select_leaving:
		return
	var numbers:Array = level_library.level_numbers
	var index:int = numbers.find(LEVEL)
	if index < 0:
		index = 0
	index = (index + step) % numbers.size()
	if index < 0:
		index += numbers.size()
	LEVEL = numbers[index]
	select_screen.set_stage(LEVEL)

func on_select_level_start() -> void:
	if select_leaving:
		return
	select_leaving = true
	# START here begins the level, it does not skip anything: the melody's
	# first play belongs to the level intro. It starts at once and bridges
	# into the intro screen, where - after the delay - the skip hint owns
	# the remaining plays.
	music.play_jingle(Music_class.Track.INTERMISSION)
	await fade_to(1.0)
	# Screen is black: drop the star field before the room appears.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(false)
	if is_instance_valid(select_screen):
		select_screen.queue_free()
		select_screen = null
	install_level(LEVEL)
	rebuild_level()
	set_game_layers_visible(true)
	if is_instance_valid(Player_link):
		CAM_link.start_position()
	await show_stage_start(true)
	select_leaving = false
	flow_busy = false
	start_camera_intro()

func show_stage_start(jingle_already_playing:bool = false) -> void:
	gameplay_active = false
	# The reveal must show the room already centered on the hero.
	if is_instance_valid(Player_link):
		CAM_link.start_position()
	Stage_TILES.hide()
	level_objects.hide()
	pixel_font.hide()
	var stage_text:PixelFont = PixelFont.new()
	stage_text.name = "StageStart"
	stage_text.char_size = Vector2(10, 10)
	stage_text.spacing = -1
	stage_text.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_text.z_as_relative = false
	stage_text.z_index = 4080
	Game_Window.add_child(stage_text)
	stage_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_text.set_text("STAGE %d START" % LEVEL, Color.WHITE)
	var score_footer:PixelFont = make_score_footer()
	Game_Window.add_child(score_footer)
	score_footer.set_text(score_footer_text(), Color.WHITE)
	# The black screen flies stars upward; they are already in flight
	# when the fade reveals them and keep flying through the fade out.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(true)
	await fade_to(0.0)
	if not jingle_already_playing or not music.is_jingle_playing():
		music.play_jingle(Music_class.Track.INTERMISSION)
	show_intro_hint()
	await wait_intro_jingle(1.8)
	await fade_to(1.0)
	hide_intro_hint()
	# Screen is black again: drop the star field, back to normal mode.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(false)
	stage_text.queue_free()
	score_footer.queue_free()
	Stage_TILES.show()
	level_objects.show()
	pixel_font.show()
	await fade_to(0.0)

func start_camera_intro() -> void:
	if not is_instance_valid(Player_link):
		return
	music.play_observe()
	gameplay_active = false
	Player_link.face_dir = 1
	Player_link.Body.scale.x = -1
	CAM_link.start_position()
	# Whole pixels: a fractional camera makes the tile grid shimmer.
	CAM_link.position = CAM_link.position.round()
	var target:Vector2 = CAM_link.position
	var speed:float = maxf(camera_sweep_speed, 1.0)
	var sweep:Tween = create_tween()
	# The reveal only ever moves along the room borders - horizontal and
	# vertical legs, never a diagonal. The corner nearest to the player is
	# entered on a straight line, then one full loop walks all four edges,
	# then the camera comes back to the player view, again one axis at a
	# time. A player in the upper-left corner therefore sees the room
	# right, down, left, up and back; from the lower-right it is the
	# mirrored loop. Every player position gets the whole room.
	var near_left:bool = absf(target.x - CAM_link.L_bound) <= absf(target.x - CAM_link.R_bound)
	var near_top:bool = absf(target.y - CAM_link.T_bound) <= absf(target.y - CAM_link.B_bound)
	var corner_x:float = CAM_link.L_bound if near_left else CAM_link.R_bound
	var corner_y:float = CAM_link.T_bound if near_top else CAM_link.B_bound
	var far_x:float = CAM_link.R_bound if near_left else CAM_link.L_bound
	var far_y:float = CAM_link.B_bound if near_top else CAM_link.T_bound
	var points:Array[Vector2] = []
	# Enter the corner vertically first so the loop's first leg does not
	# retrace the approach.
	points.append(Vector2(target.x, corner_y))
	points.append(Vector2(corner_x, corner_y))
	points.append(Vector2(far_x, corner_y))
	points.append(Vector2(far_x, far_y))
	points.append(Vector2(corner_x, far_y))
	points.append(Vector2(corner_x, corner_y))
	# Back to the player: horizontal first, then the final vertical leg.
	points.append(Vector2(target.x, corner_y))
	points.append(target)
	var previous:Vector2 = target
	for point:Vector2 in points:
		var destination:Vector2 = point.round()
		# Zero-length legs (player already on that border) are skipped so
		# the sweep never stutters or doubles back on itself.
		if destination == previous:
			continue
		var duration:float = maxf(previous.distance_to(destination) / speed, 0.001)
		var from:Vector2 = previous
		sweep.tween_method(func(value:float) -> void:
			CAM_link.position = from.lerp(destination, value).round(), 0.0, 1.0, duration)
		previous = destination
	await sweep.finished
	CAM_link.update_Dead_Zone()
	gameplay_active = true

func start_intermission() -> void:
	if flow_busy:
		return
	if editor_test_mode and is_instance_valid(level_editor):
		editor_end_test()
		return
	flow_busy = true
	gameplay_active = false
	var gold_count:int = Player_link.GOLD_collected
	var bot_count:int = BOT_TOTAL
	await fade_to(1.0)
	pixel_font.hide()
	Stage_TILES.hide()
	level_objects.hide()
	level_objects.process_mode = Node.PROCESS_MODE_DISABLED
	var layer:TileMapLayer = CAM_link.get_node("intermission_stage")
	CAM_link.position = Vector2(0, -G.Box_W)
	CAM_link.queue_redraw()
	intermission = Intermission_class.new()
	intermission.name = "Intermission"
	CAM_link.add_child(intermission)
	intermission.begin(layer, gold_count, bot_count, bonus_collected, bonus_frame)
	intermission.finished.connect(finish_intermission)
	# The victory melody starts exactly as the screen leaves the darkening
	# and the tally screen is fully visible - not a moment earlier. The
	# room theme fades out under it: LEVEL_CLEAR takes over the audio.
	music.fade_out_observe()
	await fade_to(0.0)
	music.play_jingle(Music_class.Track.LEVEL_CLEAR)

func finish_intermission() -> void:
	# The victory melody owns the tally screen: the fade waits until it
	# plays out to the end - only then the transition begins.
	await music.wait_jingle_end(0.0)
	await fade_to(1.0)
	var layer:TileMapLayer = CAM_link.get_node("intermission_stage")
	layer.hide()
	intermission.restore_placeholders(layer)
	intermission.queue_free()
	intermission = null
	add_score((Player_link.GOLD_collected + BOT_TOTAL) * 100)
	var next:int = level_library.next_level(LEVEL)
	# The final stage shows the congratulations room, then the next stage
	# still begins as usual: its intro, the camera sweep, the room theme.
	if LEVEL == VICTORY_AFTER_LEVEL:
		await show_victory_room()
	if install_level(next):
		LEVEL = next
	rebuild_level()
	await show_stage_start()
	flow_busy = false
	start_camera_intro()

# The congratulations room: the fixed camera view, a brick floor, the hero
# and three guards walking their parade, a star field behind everything and
# the blinking headlines. It owns its own tiles and sprites, so the level
# grid stays untouched behind the black fade.
func show_victory_room() -> void:
	gameplay_active = false
	# Glints of the finished room would draw over the parade: the room has
	# its own star field and nothing else.
	if is_instance_valid(sparkles):
		sparkles.clear_sparks()
	CAM_link.position = Vector2.ZERO
	victory_room = VictoryRoom_class.new()
	victory_room.name = "VictoryRoom"
	CAM_link.add_child(victory_room)
	# The parade starts behind the black fade: it is already under way when
	# the screen lightens up, and the hero runs in after the empty room.
	victory_room.begin()
	# No track of its own yet: the room theme carries the scene.
	music.play_observe()
	await fade_to(0.0)
	await victory_room.finished
	await fade_to(1.0)
	if is_instance_valid(victory_room):
		victory_room.queue_free()
	victory_room = null
	music.stop_observe()

# Rebuild the current level from its untouched editor TileMap snapshot.
func rebuild_level() -> void:
	if is_instance_valid(sparkles):
		sparkles.clear_sparks()
	for counter:Hole_delay_counter_class in HOLES_ARR:
		counter.free()
	HOLES_ARR.clear()
	dissolving_holes.clear()
	bonus_item = null
	bonus_frame = 0
	bonus_collected = false
	bot_step_claims.clear()
	bot_step_requests.clear()
	bot_step_queues.clear()
	bot_debug_paths.clear()
	bot_pathfinder.distances.clear()
	bot_path_goal = Vector2i(-1, -1)
	bot_path_cursor = 0
	bot_path_timer = 0.0
	for child:Node in level_objects.get_children():
		if child is Character_class:
			(child as Character_class).ANIM.free()
	level_objects.free()
	level_objects = Node2D.new()
	level_objects.name = "LevelObjects"
	CAM_link.add_child(level_objects)
	Stage_TILES.clear()
	for cell:Vector2i in original_level_cells:
		var data:Array = original_level_cells[cell]
		Stage_TILES.set_cell(cell, data[0], data[1], data[2])
	Stage_TILES.show()
	if not configure_room():
		push_error("The rebuilt level has no valid concrete boundary")
		return
	GOLD_TOTAL = 0
	BOT_TOTAL = 0
	exit_hidden_cells.clear()
	exit_columns.clear()
	exit_reveal_cells.clear()
	exit_revealing = false
	exit_ready = false
	level_completed = false
	exit_reveal_index = 0
	exit_reveal_timer = 0.0
	Init_Stage()
	PATH_GRID.clear()
	for row:PackedInt32Array in GRID:
		PATH_GRID.append(row.duplicate())
	for row:int in G.Rows:
		for column:int in G.Columns:
			if row < visible_top_row:
				PATH_GRID[row][column] = G.Tile.SOLID
			elif PATH_GRID[row][column] == G.Tile.WIN_LADDER:
				PATH_GRID[row][column] = G.EMPTY_CELL
	update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)
	CAM_link.configure_room_bounds()
	CAM_link.start_position()
	CAM_link.queue_redraw()
	if GOLD_TOTAL == 0 and not exit_hidden_cells.is_empty():
		Operate_with_WIN_LADDER()


func show_game_over() -> void:
	set_game_layers_visible(false)
	music.play_jingle(Music_class.Track.GAME_OVER)
	game_over_screen = GameOverScreen_class.new()
	game_over_screen.name = "GameOver"
	Game_Window.add_child(game_over_screen)
	game_over_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_over_screen.setup(SCORE, HI_SCORE, hiscore_beaten)
	game_over_screen.start_pressed.connect(on_game_over_start)
	await fade_to(0.0)
	# GAME_OVER cannot be interrupted: PRESS START appears, and START is
	# accepted, only after the melody has played out.
	await music.wait_jingle_end(0.0)
	if is_instance_valid(game_over_screen):
		game_over_screen.reveal_prompt()

# START on the game-over screen: 1.5s hold, fade, then the main menu with
# a freshly installed level 1 behind it.
func on_game_over_start() -> void:
	if game_over_leaving:
		return
	game_over_leaving = true
	await get_tree().create_timer(1.5, false).timeout
	await fade_to(1.0)
	if is_instance_valid(game_over_screen):
		game_over_screen.queue_free()
		game_over_screen = null
	var first:int = level_library.level_numbers[0] if not level_library.level_numbers.is_empty() else LEVEL
	if install_level(first):
		LEVEL = first
	rebuild_level()
	set_game_layers_visible(false)
	if is_instance_valid(menu):
		menu.refresh_hiscore()
		menu.show()
	menu_active = true
	music.play_menu()
	await fade_to(0.0)
	game_over_leaving = false
	flow_busy = false

func finish_hero_death() -> void:
	if not flow_busy or not is_instance_valid(Player_link) or Player_link.state != Character_class.STATE_DIE:
		return
	if editor_test_mode and is_instance_valid(level_editor):
		editor_end_test()
		return
	if world_mode:
		await finish_world_death()
		return
	await fade_to(1.0)
	pixel_font.hide()
	Stage_TILES.hide()
	level_objects.hide()
	level_objects.process_mode = Node.PROCESS_MODE_DISABLED
	if LIVES <= 0:
		await show_game_over()
		return
	var life_screen:PixelFont = PixelFont.new()
	life_screen.name = "LivesIntermission"
	life_screen.char_size = Vector2(10, 10)
	life_screen.spacing = -1
	life_screen.line_spacing = 8
	life_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	life_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	life_screen.z_as_relative = false
	life_screen.z_index = 4080
	Game_Window.add_child(life_screen)
	life_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	life_screen.set_text("STAGE %d\n%d LIFES LEFT" % [LEVEL, LIVES], Color.WHITE)
	var score_footer:PixelFont = make_score_footer()
	Game_Window.add_child(score_footer)
	score_footer.set_text(score_footer_text(), Color.WHITE)
	# The lost-life intro flies stars too - already in flight at reveal.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(true)
	await fade_to(0.0)
	# LOST_LIFE (from the death) -> silence -> level intro melody. The
	# screen waits for the jingle; 2s stands in while there is no audio.
	# START skips the whole wait, fading the music out first.
	show_intro_hint()
	await wait_intro_jingle(0.0)
	await wait_intro_gap()
	if not intro_skipped:
		music.play_jingle(Music_class.Track.INTERMISSION)
	await wait_intro_jingle(2.0)
	await fade_to(1.0)
	hide_intro_hint()
	# Black again: the star field gives the screen back to the room.
	if is_instance_valid(sparkles):
		sparkles.set_starfield(false)
	life_screen.queue_free()
	score_footer.queue_free()
	rebuild_level()
	pixel_font.show()
	await fade_to(0.0)
	flow_busy = false
	start_camera_intro()

# =====================================================================
# LODE RUNNER WORLD (metroidvania mode)
# =====================================================================
# The same rooms, the same characters and the same AI, wired differently:
# rooms are a graph, the hero walks from doorway to doorway, gold never
# comes back once collected and only the save rooms write the world file.

func world_log(message:String) -> void:
	if WORLD_LOG:
		print("[WORLD] ", message)

func open_world_menu() -> void:
	if flow_busy or world_mode:
		return
	flow_busy = true
	menu_active = false
	if is_instance_valid(menu):
		menu.hide()
	await fade_to(1.0)
	set_game_layers_visible(false)
	world_menu.open()
	await fade_to(0.0)
	flow_busy = false

# START inside a world room: the tabbed screen (INFO / MAP / SETTINGS).
func open_world_pause() -> void:
	if world == null or not is_instance_valid(world_pause):
		return
	# A doorway in flight owns the screen: START must not freeze it halfway.
	if flow_busy or room_busy or transition_lock > 0.0 or gameplay_active == false:
		return
	get_tree().paused = true
	music.pause_all_sfx()
	world_pause.open(world, world_map_rooms)

# The window is dismissed: the room runs again, unless the pause screen is up.
## The room stops while the window is up: the hero has just found something.
func show_item_window(weapon_id:String) -> void:
	if not is_instance_valid(item_window):
		return
	# Death, a doorway or the end of the stage wins: no window over them.
	if flow_busy or level_completed or not world_mode:
		return
	gameplay_active = false
	item_window.open_item(weapon_id)

func on_item_window_closed() -> void:
	if world_mode and not world_pause.visible:
		gameplay_active = true

func on_world_pause_resume() -> void:
	if is_instance_valid(world_pause):
		world_pause.hide()
	get_tree().paused = false
	music.resume_all_sfx()
	# The same START press must not open the screen again next frame.
	pause_input_lock = 0.2

func on_world_pause_options() -> void:
	if is_instance_valid(world_pause):
		world_pause.hide()
	options_from_pause = true
	if is_instance_valid(options_menu):
		options_menu.open()

# INVENTORY -> a gun is taken in hand: the hero's frames and his next shot
# both follow it, and the screen redraws itself.
func on_world_pause_weapon(id:String) -> void:
	if world == null or not world.equip(id):
		return
	apply_hero_weapon()
	update_world_hud()
	if is_instance_valid(world_pause):
		world_pause.refresh()

# SETTINGS -> BACK TO EDITOR: the row only exists for a sandbox run started
# from the room editor, and it is the quick way back to what was being drawn.
func on_world_pause_editor() -> void:
	if not is_instance_valid(world_pause) or world == null or not world.no_save:
		return
	world_pause.hide()
	get_tree().paused = false
	music.resume_all_sfx()
	if flow_busy:
		return
	var back_room:String = room_id if room_id != "" else world.room
	sandbox_back_to_editor(back_room)

# SETTINGS -> EXIT: a hard exit. Only the checkpoints are on disk, so the
# run continues from the last save room when the world is entered again. A
# sandbox run leaves to the menu like any other - the editor row is the way
# back to the room being drawn.
func on_world_pause_exit() -> void:
	if is_instance_valid(world_pause):
		world_pause.hide()
	on_pause_exit()

func on_world_menu_back() -> void:
	if flow_busy:
		return
	flow_busy = true
	world_menu.hide()
	await fade_to(1.0)
	if is_instance_valid(menu):
		menu.refresh_hiscore()
		menu.show()
	menu_active = true
	music.play_menu()
	await fade_to(0.0)
	flow_busy = false

func on_world_continue() -> void:
	start_world(true)

func on_world_new_game() -> void:
	start_world(false)

func start_world(load_save:bool) -> void:
	if flow_busy or world_mode:
		return
	flow_busy = true
	if is_instance_valid(world_menu):
		world_menu.hide()
	await fade_to(1.0)
	music.fade_out_menu()
	var world_name:String = WorldState_class.DEFAULT_WORLD
	var start:Dictionary = level_library.world_start(world_name)
	if start.is_empty():
		push_error("World mode: no rooms in " + world_name)
		await fade_to(1.0)
		if is_instance_valid(menu):
			menu.show()
		menu_active = true
		music.play_menu()
		await fade_to(0.0)
		flow_busy = false
		return
	world_log("start " + world_name + " room=" + str(start.room) + " at=" + str(start.at))
	world = WorldState_class.new()
	world.total_gold = level_library.world_total_gold(world_name)
	world_log("rooms=" + str(level_library.world_room_ids(world_name).size()) + " gold_in_world=" + str(world.total_gold))
	var loaded:bool = load_save and world.load_save()
	if not loaded:
		world.begin_new(world_name, str(start.room), start.at)
	# The map keeps its own bookkeeping: how many screens the world has in
	# total (the percentage base) and where each room sits on the grid.
	world.total_screens = level_library.world_total_screens(world_name)
	world_map_rooms = level_library.world_map_rooms(world_name)
	park_rooms_without_map_cell()
	world_log("screens_in_world=" + str(world.total_screens) + " map_rooms=" + str(world_map_rooms.size()))
	world_mode = true
	menu_active = false
	world_hud.setup(world)
	world_hud.show_bar(false)
	world_hud.show()
	pixel_font.hide()
	set_game_layers_visible(true)
	await enter_room(world.room, world.at, 1, true)
	if not world_mode:
		# The room could not be built: enter_room already went back to the menu.
		flow_busy = false
		return
	await fade_to(0.0)
	music.play_observe()
	flow_busy = false

# The world editor plays a room with its real doorways before saving it:
# same world machinery, but nothing is written and a death returns to the
# room under test.
func start_world_sandbox(start_room:String) -> void:
	if flow_busy or world_mode:
		return
	flow_busy = true
	var world_name:String = WorldState_class.DEFAULT_WORLD
	var start_data:Dictionary = level_library.load_world_room(start_room)
	if start_data.is_empty():
		push_error("World sandbox: no room " + start_room)
		flow_busy = false
		return
	await fade_to(1.0)
	if is_instance_valid(level_editor):
		level_editor.queue_free()
		level_editor = null
	editor_test_mode = false
	world_log("sandbox " + start_room)
	world = WorldState_class.new()
	world.no_save = true
	world.total_gold = level_library.world_total_gold(world_name)
	world.begin_new(world_name, start_room, level_library.hero_cell_of(start_data))
	# A room under test opens with the whole kit: the guns are meant to be
	# tried here, and nothing is written to disk anyway.
	for gun:String in Weapons_class.PICKABLE:
		world.add_weapon(gun)
	world.total_screens = level_library.world_total_screens(world_name)
	world_map_rooms = level_library.world_map_rooms(world_name)
	park_rooms_without_map_cell()
	world_mode = true
	menu_active = false
	world_hud.setup(world)
	world_hud.show_bar(false)
	world_hud.show()
	pixel_font.hide()
	set_game_layers_visible(true)
	await enter_room(start_room, world.at, 1, true)
	if not world_mode:
		flow_busy = false
		return
	await fade_to(0.0)
	music.play_observe()
	flow_busy = false

# Leaving through the pause menu EXIT: back to the main menu, classic
# layers restored, the world state dropped (the file keeps the progress).
func leave_world_to_menu() -> void:
	reset_room_fade()
	await fade_to(1.0)
	world_mode = false
	room_busy = false
	entry_grace = 0.0
	transition_lock = 0.0
	save_lock = false
	world = null
	room_id = ""
	room_data = {}
	room_exits.clear()
	room_objects.clear()
	room_crystals.clear()
	room_sockets.clear()
	clear_world_markers()
	# Classic stages live behind a hidden headroom row again.
	visible_top_row = 1
	if is_instance_valid(world_hud):
		world_hud.hide()
	if is_instance_valid(world_pause):
		world_pause.hide()
	if is_instance_valid(sparkles):
		sparkles.clear_sparks()
	music.stop_observe()
	set_game_layers_visible(false)
	if is_instance_valid(menu):
		menu.refresh_hiscore()
		menu.show()
	menu_active = true
	music.play_menu()
	await fade_to(0.0)

# Sandbox -> editor: the world layers are dropped and the tile editor opens
# on the room that was just played.
func sandbox_back_to_editor(back_room:String) -> void:
	if flow_busy or is_instance_valid(level_editor):
		return
	flow_busy = true
	reset_room_fade()
	await fade_to(1.0)
	world_mode = false
	room_busy = false
	entry_grace = 0.0
	transition_lock = 0.0
	save_lock = false
	world = null
	room_id = ""
	room_data = {}
	room_exits.clear()
	room_objects.clear()
	room_crystals.clear()
	room_sockets.clear()
	clear_world_markers()
	visible_top_row = 1
	if is_instance_valid(world_hud):
		world_hud.hide()
	if is_instance_valid(world_pause):
		world_pause.hide()
	if is_instance_valid(sparkles):
		sparkles.clear_sparks()
	music.stop_observe()
	set_game_layers_visible(false)
	level_editor = LevelEditor_class.new()
	level_editor.name = "LevelEditor"
	Game_Window.add_child(level_editor)
	level_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_editor.closed.connect(close_editor)
	level_editor.test_requested.connect(editor_start_test)
	level_editor.world_test_requested.connect(editor_world_test)
	level_editor.test_exited.connect(editor_end_test)
	level_editor.open_world_room(back_room)
	music.play_observe()
	await fade_to(0.0)
	flow_busy = false

# ---------------- rooms ----------------

# Coming up or down a ladder, the hero holds the rung he lands on: the room
# file points the doorway at a ladder cell, and the walk animation of the
# ladder is the grip.
func grab_entry_ladder(side:String) -> void:
	if not is_instance_valid(Player_link):
		return
	if side != "north" and side != "south":
		return
	var cell:Vector2i = Vector2i(Player_link.xi, Player_link.yi)
	if cell.x < 0 or cell.y < 0 or cell.y >= G.Rows or cell.x >= G.Columns:
		return
	# The room grid belongs to this script, not to Global: no dot here.
	if GRID[cell.y][cell.x] != G.Tile.LADDER and GRID[cell.y][cell.x] != G.Tile.WIN_LADDER:
		return
	Player_link.enter_state(Character_class.STATE_WALK_LADDER)

# The hero comes out exactly on the doorway of the new room - the marker that
# leads back where he came from, which is the mirror of the one he used - or on
# the ladder under it. Only a room without such a doorway falls back to the
# entry cell stored in the exit.
func door_landing_cell(at:Vector2i, side:String, from_room:String) -> Vector2i:
	var back_side:String = LevelLibrary.opposite_side(side)
	if back_side == "" or from_room == "":
		return at
	var exits:Variant = room_data.get("exits", [])
	if not exits is Array:
		return at
	for value:Variant in (exits as Array):
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		if str(doorway.get("side", "")) != back_side:
			continue
		if str(doorway.get("to", "")) != from_room:
			continue
		var cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		if cell.x >= 0 and cell.y >= 0:
			return cell
	return at

# ---------------------------------------------------------------- weapons

## A bullet leaves the muzzle and flies on its own (see ShotProjectile_class).
## One shot costs one bullet: a gun that needs a faster rate simply pulls the
## trigger again.
func fire_bullet(weapon:String, muzzle:Vector2, direction:int) -> void:
	if not is_instance_valid(level_objects):
		return
	var bullet:ShotProjectile_class = ShotProjectile_class.new()
	bullet.weapon = weapon
	bullet.direction = Vector2i(direction, 0)
	bullet.position = muzzle
	level_objects.add_child(bullet)

## The beam of a ray gun, held: the hero keeps the trigger down and the beam
## stays on, re-aimed every frame from his muzzle. A special block under it is
## dragged one cell - slowly, see BlockGlide_class.
func hold_beam(weapon:String, muzzle:Vector2, direction:int) -> void:
	if not is_instance_valid(level_objects):
		return
	if not is_instance_valid(beam_node):
		beam_node = PullBeam_class.new()
		beam_node.persistent = true
		level_objects.add_child(beam_node)
	beam_node.setup(weapon, muzzle, direction)
	# Nothing is dragged while a block is already on its way.
	if is_instance_valid(block_glide) or not beam_node.hit_special or beam_node.hit_cell.x < 0:
		return
	start_block_glide(beam_node.hit_cell, Vector2i(beam_node.direction * beam_node.mode, 0))

func release_beam() -> void:
	if is_instance_valid(beam_node):
		beam_node.queue_free()
	beam_node = null

## A block is dragged, not teleported: the map cell goes quiet, the travelling
## picture is the glide node, and the grid keeps the block solid where it
## started until it lands (so nothing walks into the gap behind it).
func start_block_glide(cell:Vector2i, step:Vector2i) -> bool:
	if step == Vector2i.ZERO or is_instance_valid(block_glide):
		return false
	var to_cell:Vector2i = cell + step
	if not block_can_slide(cell, to_cell):
		return false
	var tile:int = GRID[cell.y][cell.x]
	block_glide = BlockGlide_class.new()
	block_glide.setup(cell, to_cell, tile, cell_is_special(cell))
	level_objects.add_child(block_glide)
	glide_block_cell = cell
	Stage_TILES.erase_cell(cell + room_origin)
	# The travelling picture carries the tint itself: the still layer drops it
	# here, or the block would be seen twice.
	special_cells.erase(cell)
	refresh_special_tint()
	# The block is already inside the next cell, even if only partly: that cell
	# is solid from now on, so neither the hero nor a bot walks into it.
	GRID[to_cell.y][to_cell.x] = tile
	PATH_GRID[to_cell.y][to_cell.x] = tile
	# A falling block can not be grabbed again on the way down: two falls for
	# one block were how a second copy appeared.
	drop_pending_fall(cell)
	music.play_sfx("step_B", 0)
	return true

func cell_is_falling(cell:Vector2i) -> bool:
	for entry:Variant in falling_blocks:
		if (entry as Dictionary).get("cell", Vector2i(-1, -1)) == cell:
			return true
	return false

## A block that is on its way somewhere is not falling any more.
func drop_pending_fall(cell:Vector2i) -> void:
	for index:int in range(falling_blocks.size() - 1, -1, -1):
		if (falling_blocks[index] as Dictionary).get("cell", Vector2i(-1, -1)) == cell:
			falling_blocks.remove_at(index)

func block_can_slide(cell:Vector2i, to_cell:Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		return false
	# A block mid-fall belongs to gravity, not to the beam: grabbing it there
	# left a copy behind at the cell it fell from.
	if cell_is_falling(cell):
		return false
	if to_cell.x < 0 or to_cell.y < 0 or to_cell.x >= G.Columns or to_cell.y >= G.Rows:
		return false
	if GRID[cell.y][cell.x] < G.Tile.BRICKS:
		return false
	if GRID[to_cell.y][to_cell.x] >= G.Tile.BRICKS:
		return false
	# The hero is a body: a block never lands on him.
	if is_instance_valid(Player_link) and Player_link.xi == to_cell.x and Player_link.yi == to_cell.y:
		return false
	return true

# The block's edge is where the beam ends while it travels, and the landing is
# done here: the cells, the tint and the gravity all change in one place.
func update_block_glide() -> void:
	if not is_instance_valid(block_glide):
		return
	# The beam stays glued to the travelling edge, but the block needs no
	# beam to finish its cell: it never slides back.
	if is_instance_valid(beam_node):
		beam_node.forced_hit = true
		beam_node.forced_point = block_glide.near_edge(beam_node.direction)
	if block_glide.finished:
		finish_block_glide()

func finish_block_glide() -> void:
	var from_cell:Vector2i = glide_block_cell
	var to_cell:Vector2i = block_glide.to_cell
	var tile:int = block_glide.tile
	var was_special:bool = block_glide.special
	block_glide.queue_free()
	block_glide = null
	glide_block_cell = Vector2i(-1, -1)
	if is_instance_valid(beam_node):
		beam_node.forced_hit = false
	# The block never leaves the room and never lands on the hero: a landing
	# that has to be called off puts it back where it started.
	if to_cell.x < 0 or to_cell.y < 0 or to_cell.x >= G.Columns or to_cell.y >= G.Rows \
			or (is_instance_valid(Player_link) and Player_link.xi == to_cell.x and Player_link.yi == to_cell.y):
		# The block never leaves the room and never lands on the hero: it stays
		# where it started, and the cell it was crossing becomes empty again.
		if to_cell.x >= 0 and to_cell.y >= 0 and to_cell.x < G.Columns and to_cell.y < G.Rows:
			if GRID[to_cell.y][to_cell.x] == tile:
				GRID[to_cell.y][to_cell.x] = G.EMPTY_CELL
				PATH_GRID[to_cell.y][to_cell.x] = G.EMPTY_CELL
		Stage_TILES.set_cell(from_cell + room_origin, 0, Vector2i(tile, 0))
		if was_special:
			special_cells[from_cell] = true
			refresh_special_tint()
		return
	GRID[from_cell.y][from_cell.x] = G.EMPTY_CELL
	PATH_GRID[from_cell.y][from_cell.x] = G.EMPTY_CELL
	GRID[to_cell.y][to_cell.x] = tile
	PATH_GRID[to_cell.y][to_cell.x] = tile
	Stage_TILES.set_cell(to_cell + room_origin, 0, Vector2i(tile, 0))
	if was_special:
		special_cells.erase(from_cell)
		special_cells[to_cell] = true
		refresh_special_tint()
		# Dragged over a gap, the block now has nothing under it and falls.
		start_block_fall(to_cell)

## The door gun's bullet does not stop at a special block: the block is
## dissolved, the way its gun opens ways. The tint and the cell go with it.
func dissolve_special_block(cell:Vector2i) -> void:
	if not cell_is_special(cell):
		return
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		return
	GRID[cell.y][cell.x] = G.EMPTY_CELL
	PATH_GRID[cell.y][cell.x] = G.EMPTY_CELL
	Stage_TILES.erase_cell(cell + room_origin)
	special_cells.erase(cell)
	refresh_special_tint()
	music.play_sfx("floor_shoot", 2)

func cell_is_special(cell:Vector2i) -> bool:
	return special_cells.has(cell)

# The blocks the beam moved: the yellow tint follows the block, so the room
# never lies about which block is special.
func shift_special_block(cell:Vector2i, step:Vector2i) -> bool:
	if not cell_is_special(cell):
		return false
	var to_cell:Vector2i = cell + step
	if not move_wall_cell(cell, to_cell):
		return false
	special_cells.erase(cell)
	special_cells[to_cell] = true
	refresh_special_tint()
	# Shoved into the air, the block drops into the gap it was pushed over.
	start_block_fall(to_cell)
	return true

## A special block that was shoved into a gap falls: a block in the air is
## heavier than the beam that moved it. It drops one cell per BLOCK_FALL_SECONDS
## until something holds it - the floor, another block, or the hero himself.
func start_block_fall(cell:Vector2i) -> void:
	for entry:Variant in falling_blocks:
		if (entry as Dictionary).get("cell", Vector2i(-1, -1)) == cell:
			return
	falling_blocks.append({"cell": cell, "timer": BLOCK_FALL_SECONDS})

func process_falling_blocks(delta:float) -> void:
	if falling_blocks.is_empty():
		return
	for index:int in range(falling_blocks.size() - 1, -1, -1):
		var entry:Dictionary = falling_blocks[index]
		entry.timer = float(entry.timer) - delta
		if float(entry.timer) > 0.0:
			continue
		var cell:Vector2i = entry.cell
		var below:Vector2i = cell + Vector2i(0, 1)
		if below.y >= G.Rows or GRID[below.y][below.x] >= G.Tile.BRICKS:
			falling_blocks.remove_at(index)
			continue
		if is_instance_valid(Player_link) and Player_link.xi == below.x and Player_link.yi == below.y:
			# The hero stands in the gap: the block waits above him.
			entry.timer = BLOCK_FALL_SECONDS
			continue
		if not move_wall_cell(cell, below):
			falling_blocks.remove_at(index)
			continue
		special_cells.erase(cell)
		special_cells[below] = true
		refresh_special_tint()
		entry.cell = below
		entry.timer = BLOCK_FALL_SECONDS

func refresh_special_tint() -> void:
	if not is_instance_valid(special_tint):
		return
	var cells:Array[Vector2i] = []
	for value:Variant in special_cells.keys():
		cells.append(value as Vector2i)
	special_tint.set_cells(cells)

# The room data keeps the special blocks as plain cells; the tint layer and
# the set the beam asks are built from it once per room.
func build_special_cells(room_data:Dictionary) -> void:
	special_cells.clear()
	var raw:Variant = room_data.get("special", [])
	if raw is Array:
		for value:Variant in (raw as Array):
			var cell:Vector2i = WorldState_class.cell_from_array(value, Vector2i(-1, -1))
			if cell.x >= 0 and cell.y >= 0 and cell.x < G.Columns and cell.y < G.Rows:
				special_cells[cell] = true
	special_tint = null
	if is_instance_valid(level_objects):
		special_tint = SpecialTint_class.new()
		level_objects.add_child(special_tint)
	refresh_special_tint()

## The door gun broke a brick of a wall: the cell becomes air on both pages,
## so the whole room agrees the way is open.
func break_wall_cell(cell:Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		return
	if GRID[cell.y][cell.x] != G.Tile.BRICKS:
		return
	# The frame of the room is not a wall to break: a hole there would lead
	# nowhere. Only the bricks inside the frame open.
	if cell.x <= 0 or cell.y <= 0 or cell.x >= G.Columns - 1 or cell.y >= G.Rows - 1:
		return
	GRID[cell.y][cell.x] = G.EMPTY_CELL
	PATH_GRID[cell.y][cell.x] = G.EMPTY_CELL
	Stage_TILES.erase_cell(cell + room_origin)
	# A broken brick can never stay special.
	special_cells.erase(cell)
	refresh_special_tint()
	music.play_sfx("floor_shoot", 2)

## A concrete block of the room is shoved one cell by a beam gun. Both grids
## and the tile layer follow, so the block never exists in one of them only.
func move_wall_cell(from_cell:Vector2i, to_cell:Vector2i) -> bool:
	if from_cell.x < 0 or from_cell.y < 0 or from_cell.x >= G.Columns or from_cell.y >= G.Rows:
		return false
	if to_cell.x < 0 or to_cell.y < 0 or to_cell.x >= G.Columns or to_cell.y >= G.Rows:
		return false
	var tile:int = GRID[from_cell.y][from_cell.x]
	if tile != G.Tile.BRICKS and tile != G.Tile.SOLID:
		return false
	if GRID[to_cell.y][to_cell.x] >= G.Tile.BRICKS:
		return false
	# The hero is a body: a block never lands on him.
	if is_instance_valid(Player_link) and Player_link.xi == to_cell.x and Player_link.yi == to_cell.y:
		return false
	GRID[from_cell.y][from_cell.x] = G.EMPTY_CELL
	PATH_GRID[from_cell.y][from_cell.x] = G.EMPTY_CELL
	GRID[to_cell.y][to_cell.x] = tile
	PATH_GRID[to_cell.y][to_cell.x] = tile
	Stage_TILES.erase_cell(from_cell + room_origin)
	Stage_TILES.set_cell(to_cell + room_origin, 0, Vector2i(tile, 0))
	return true

# The doorway as one uncontrollable movement: a last step over the edge, the
# room darkens under the hero, the swap happens on the dark while he slides to
# his new doorway, the dark lifts. Nothing here can be cancelled half way -
# that is what keeps a player from hopping back and forth on an edge.
func cross_door(target:String, at:Vector2i, side:String, facing:int) -> void:
	if room_busy or flow_busy or world == null:
		return
	gameplay_active = false
	transition_lock = WORLD_TRANSITION_LOCK
	set_hero_above_room_fade(true)
	await hero_step_through(side)
	if world == null:
		return
	room_busy = false
	await enter_room(target, at, facing, false, side)

# A frozen run frame carries the hero half a cell further, over the edge.
func hero_step_through(side:String) -> void:
	if not is_instance_valid(Player_link):
		return
	var step:Vector2i = LevelLibrary.side_delta(side)
	if step == Vector2i.ZERO:
		return
	var target:Vector2 = Player_link.position + Vector2(step) * float(G.Box_W) * 0.5
	var tween:Tween = create_tween()
	tween.tween_property(Player_link, "position", target, DOOR_STEP_SECONDS)
	await tween.finished

# The hero keeps his screen spot across the swap (so he never jumps), then
# slides on the dark to the doorway of the new room: a doorway that opens east
# drops him at the left edge of the room, so he crosses the screen visibly.
func slide_hero_into_room(from_screen:Vector2, at:Vector2i, facing:int) -> void:
	if not is_instance_valid(Player_link):
		return
	var target:Vector2 = Player_link.position
	Player_link.position = from_screen - Vector2(CAM_link.position)
	var tween:Tween = create_tween()
	tween.tween_property(Player_link, "position", target, DOOR_SLIDE_SECONDS)
	await tween.finished
	# The last pixel matters: he has to stand in the middle of the doorway,
	# with the body inside its tile, not a cell further in.
	place_hero(at, facing)

# Walk through a doorway: rebuild the target room, put the hero on the
# entry cell and let the guards sleep for a moment.
func enter_room(id:String, at:Vector2i, facing:int, instant:bool = false, side:String = "") -> void:
	if world == null or room_busy:
		return
	room_busy = true
	gameplay_active = false
	save_lock = false
	transition_lock = WORLD_TRANSITION_LOCK
	var from_room:String = room_id
	# Where the hero stands on the screen now: he keeps that spot while the
	# room is swapped, then slides to the doorway of the new room.
	var slide_from:Vector2 = Vector2.ZERO
	var sliding:bool = false
	if not instant and is_instance_valid(Player_link) and is_instance_valid(CAM_link):
		slide_from = Player_link.position + Vector2(CAM_link.position)
		sliding = true
	if not instant:
		# The hero stays on the dark: the room fades under him, the swap
		# happens while he is the only thing on screen.
		set_hero_above_room_fade(true)
		await room_fade_to(1.0)
	room_id = id
	world.room = id
	world.visited[id] = true
	room_data = level_library.load_world_room(id)
	if room_data.is_empty():
		push_error("World room not found: " + id)
		world_log("MISSING room " + id + " - back to the menu")
		room_busy = false
		await leave_world_to_menu()
		return
	# Dormant doors get their room from the map first: the landing cell is the
	# reciprocal doorway, and that doorway has to exist before it is looked up.
	room_exits = room_data.get("exits", [])
	resolve_door_targets()
	at = door_landing_cell(at, side, from_room)
	world.at = at
	world_log("enter " + id + " at " + str(at))
	room_objects = room_data.get("objects", [])
	rebuild_world_room(at, facing)
	if sliding:
		await slide_hero_into_room(slide_from, at, facing)
	# The cell the hero stands on is a door often enough (the way back sits
	# on the landing cell): it stays quiet until he steps off.
	door_entry_cell = at
	if is_instance_valid(Player_link):
		door_entry_cell = Vector2i(Player_link.xi, Player_link.yi)
	# The doorway he came out of is not a trap: one release, then he may walk
	# straight back the way he came.
	door_armed = false
	# A doorway of the ladder kind drops the hero on the rung, holding it,
	# instead of standing on it like on a floor.
	grab_entry_ladder(side)
	set_game_layers_visible(true)
	Stage_TILES.show()
	level_objects.show()
	pixel_font.hide()
	update_world_hud()
	if not instant:
		await room_fade_to(0.0)
		set_hero_above_room_fade(false)
	gameplay_active = true
	room_busy = false

func configure_world_room() -> bool:
	room_origin = room_rect.position
	room_size = room_rect.size
	if room_size.x < 3 or room_size.y < 3:
		return false
	G.Columns = room_size.x
	G.Rows = room_size.y
	# The TileMap stays anchored exactly like the classic rooms: tiles are
	# stored in room coordinates plus the rectangle origin. Without this the
	# room inherited the offset of the last classic stage and drew itself
	# shifted (a screen with no room on it).
	Stage_TILES.position = -Vector2(room_origin * G.Box_W)
	# The world rooms have no hidden headroom: the whole rectangle plays.
	visible_top_row = 0
	return true

# Place the room tiles exactly as the file stores them - no frame is added,
# the room rectangle itself seals the hero in and the shape comes from the
# tiles.
func install_world_room_data(data:Dictionary) -> bool:
	if data.is_empty():
		return false
	var width:int = int(data.get("width", 0))
	var height:int = int(data.get("height", 0))
	if width < 3 or height < 3:
		return false
	var rect_value:Variant = data.get("rect", null)
	if rect_value is Array and (rect_value as Array).size() >= 4:
		room_rect = Rect2i(int(rect_value[0]), int(rect_value[1]), int(rect_value[2]), int(rect_value[3]))
	else:
		room_rect = Rect2i(0, 0, width, height)
	Stage_TILES.clear()
	for row:int in height:
		for column:int in width:
			var tile:int = int(data.tiles[row][column])
			if tile != G.EMPTY_CELL:
				Stage_TILES.set_cell(Vector2i(column, row) + room_rect.position, 0, Vector2i(tile, 0))
	return true

func rebuild_world_room(at_cell:Vector2i, facing:int) -> void:
	# The marker leaves the board: the world says where the hero stands.
	var marker:Vector2i = clear_hero_marker(room_data)
	special_tint = null
	falling_blocks.clear()
	beam_node = null
	block_glide = null
	glide_block_cell = Vector2i(-1, -1)
	if is_instance_valid(sparkles):
		sparkles.clear_sparks()
	for counter:Hole_delay_counter_class in HOLES_ARR:
		counter.free()
	HOLES_ARR.clear()
	dissolving_holes.clear()
	bonus_item = null
	bonus_frame = 0
	bonus_collected = false
	bot_step_claims.clear()
	bot_step_requests.clear()
	bot_step_queues.clear()
	bot_debug_paths.clear()
	bot_pathfinder.distances.clear()
	bot_path_goal = Vector2i(-1, -1)
	bot_path_cursor = 0
	bot_path_timer = 0.0
	for child:Node in level_objects.get_children():
		if child is Character_class:
			(child as Character_class).ANIM.free()
	level_objects.free()
	level_objects = Node2D.new()
	level_objects.name = "LevelObjects"
	CAM_link.add_child(level_objects)
	clear_world_markers()
	install_world_room_data(room_data)
	Stage_TILES.show()
	if not configure_world_room():
		push_error("World room has no usable rectangle: " + room_id)
		return
	GOLD_TOTAL = 0
	BOT_TOTAL = 0
	exit_hidden_cells.clear()
	exit_columns.clear()
	exit_reveal_cells.clear()
	exit_revealing = false
	exit_ready = false
	level_completed = false
	exit_reveal_index = 0
	exit_reveal_timer = 0.0
	Init_Stage()
	# The doorway says where the hero stands. If that cell is gone (a room was
	# redrawn, an old start was stored), the marker the author drew is the next
	# best answer, and only then the first free cell from the bottom.
	var entry:Vector2i = at_cell
	if not cell_is_free_for_hero(entry):
		entry = marker if marker.x >= 0 else safe_hero_cell(at_cell)
	if not is_instance_valid(Player_link):
		create_Player_Character(entry, false)
	place_hero(entry, facing)
	apply_hero_weapon()
	apply_world_gold_state()
	build_world_objects()
	# The special blocks come after the markers so their tint sits under them
	# but over the tiles of the fresh room.
	build_special_cells(room_data)
	# Standing on a save point is not a reason to save: the hero has just
	# arrived (often exactly from the save itself). The point only wakes when
	# he steps off it and comes back.
	save_lock = true
	PATH_GRID.clear()
	for row:PackedInt32Array in GRID:
		PATH_GRID.append(row.duplicate())
	discover_hero_screen()
	update_world_hud()
	CAM_link.configure_room_bounds()
	if is_instance_valid(Player_link):
		CAM_link.start_position()
	else:
		push_error("World room has no HERO marker: " + room_id)
		CAM_link.position = Vector2.ZERO
	CAM_link.queue_redraw()
	entry_grace = WORLD_ENTRY_GRACE
	transition_lock = WORLD_TRANSITION_LOCK
	world_log("room %s %dx%d grid=%dx%d gold=%d bots=%d hero=%s" % [
		room_id, room_size.x, room_size.y, G.Columns, G.Rows, GOLD_TOTAL, BOT_TOTAL,
		str(is_instance_valid(Player_link))])

# Is the cell free for the hero's feet (the room may have been redrawn since
# the doorway was written)?
func cell_is_free_for_hero(cell:Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		return false
	var value:int = GRID[cell.y][cell.x]
	# The hero marker counts as free: that is exactly the cell the author drew
	# him on, and reading it as a wall used to drop him somewhere on the left.
	return value < G.Tile.BRICKS or value == G.Tile.HERO

# The hero marker of a room is a spawn point, not a piece of the room: it is
# taken out of the data before the room is built, so the hero stands on the
# marker instead of in front of a ghost of himself. Returns the cell it was
# on, so a caller may use it as a fallback spawn.
func clear_hero_marker(room_data:Dictionary) -> Vector2i:
	var rows:Variant = room_data.get("tiles", [])
	if not rows is Array:
		return Vector2i(-1, -1)
	var found:Vector2i = Vector2i(-1, -1)
	for y:int in (rows as Array).size():
		var row:Variant = (rows as Array)[y]
		if not row is Array:
			continue
		for x:int in (row as Array).size():
			if int((row as Array)[x]) == G.Tile.HERO:
				(row as Array)[x] = G.EMPTY_CELL
				if found.x < 0:
					found = Vector2i(x, y)
	return found

# The doorway cell if it still works, otherwise the first free cell from the
# bottom of the room: a redrawn room must never drop the hero inside a wall.
func safe_hero_cell(preferred:Vector2i) -> Vector2i:
	if cell_is_free_for_hero(preferred):
		return preferred
	for row:int in range(G.Rows - 1, -1, -1):
		for column:int in G.Columns:
			if GRID[row][column] < G.Tile.BRICKS:
				return Vector2i(column, row)
	return preferred

func place_hero(cell:Vector2i, facing:int) -> void:
	if not is_instance_valid(Player_link):
		return
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		return
	Player_link.xi = cell.x
	Player_link.yi = cell.y
	Player_link.x = cell.x * G.Box_W + G.Box_hW
	Player_link.y = cell.y * G.Box_W + G.Box_hW
	Player_link.x_offset = 0
	Player_link.y_offset = 0
	Player_link.position = Vector2(Player_link.x, Player_link.y)
	Player_link.face_dir = facing
	Player_link.Body.scale.x = -facing
	# The cell must be known before the pose: a ladder pose asks the room
	# what stands under the feet.
	Player_link.update_cell_info()
	Player_link.enter_state(Character_class.STATE_IDLE)
	G.Player = Player_link
	# The debug readout follows the hero in world mode: the guards of the
	# previous room are gone, and their memory must not outlive them.
	G.Observe_Target = Player_link
	world_log("hero at " + str(cell))

# Piles the hero already collected are gone for good: the room is rebuilt
# from its file and every pile whose HOME cell is in the save is dropped.
func apply_world_gold_state() -> void:
	if world == null:
		return
	for index:int in range(GOLD_ARR.size() - 1, -1, -1):
		var pile:Object_class = GOLD_ARR[index]
		if not is_instance_valid(pile):
			GOLD_ARR.remove_at(index)
			continue
		var home:Vector2i = pile.gold_home
		if home == Vector2i(-1, -1):
			home = cell_from_position(pile.position)
		if not world.is_collected(room_id, home):
			continue
		GOLD_ARR.remove_at(index)
		if home.x >= 0 and home.x < G.Columns and home.y >= 0 and home.y < G.Rows:
			GOLD_GRID[home.y][home.x] = 0
		GOLD_TOTAL = maxi(GOLD_TOTAL - 1, 0)
		pile.queue_free()

# The hero carries what the world says he carries.
func apply_hero_weapon() -> void:
	if not is_instance_valid(Player_link) or world == null:
		return
	Player_link.set_weapon(world.weapon)

func clear_world_markers() -> void:
	for marker:Node2D in world_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	world_markers.clear()
	room_crystals.clear()
	room_sockets.clear()
	save_cell = Vector2i(-1, -1)

# Save points, keys and sockets are drawn as code-made placeholders until
# the real sprites land.
func build_world_objects() -> void:
	save_cell = Vector2i(-1, -1)
	room_weapon_items.clear()
	for object:Variant in room_objects:
		if not object is Dictionary:
			continue
		var entry:Dictionary = object
		var kind:String = str(entry.get("type", ""))
		# A gun already in the kit is not lying in the room any more: the room
		# file still lists it, the game does not.
		if kind == "weapon" and world != null and world.has_weapon(str(entry.get("weapon", ""))):
			continue
		var cell:Vector2i = WorldState_class.cell_from_array(entry.get("cell", []), Vector2i(-1, -1))
		if cell.x < 0 or cell.y < 0:
			continue
		# A gun lies on an altar: light, sparks and a spinning diamond in the
		# colour of the gun, not a plain placeholder cross.
		if kind == "weapon":
			var pedestal:WeaponPedestal_class = WeaponPedestal_class.new()
			pedestal.weapon = str(entry.get("weapon", ""))
			pedestal.position = get_position_from_GRID_indexes(cell)
			level_objects.add_child(pedestal)
			world_markers.append(pedestal)
			room_weapon_items.append({"cell": cell, "weapon": pedestal.weapon, "node": pedestal})
			# The window waits for the altar to go out, as if the light was
			# what carried the gun to the hero.
			pedestal.faded.connect(show_item_window.bind(pedestal.weapon))
			continue
		var marker:WorldMarker_class = WorldMarker_class.new()
		marker.kind = kind
		marker.colour = str(entry.get("color", ""))
		marker.position = get_position_from_GRID_indexes(cell)
		level_objects.add_child(marker)
		world_markers.append(marker)
		match kind:
			"save":
				if save_cell == Vector2i(-1, -1):
					save_cell = cell
			"crystal":
				room_crystals.append({"cell": cell, "color": marker.colour, "node": marker})
			"socket":
				var open_cells:Array = []
				var raw:Variant = entry.get("opens", [])
				if raw is Array:
					for value:Variant in (raw as Array):
						var point:Vector2i = WorldState_class.cell_from_array(value, Vector2i(-1, -1))
						if point.x >= 0 and point.y >= 0:
							open_cells.append(point)
				var already:bool = world != null and world.has_socket(room_id, marker.colour)
				if already:
					open_socket_cells(open_cells)
					if is_instance_valid(marker):
						marker.queue_free()
				else:
					room_sockets.append({"cell": cell, "color": marker.colour, "opens": open_cells, "node": marker})

# The map cell of a room, as the world map describes it.
func map_cell_of_room(id:String) -> Vector2i:
	for value:Variant in world_map_rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		if str(room.get("id", "")) == id:
			return room.get("map", Vector2i(-1, -1))
	return Vector2i(-1, -1)

## A door laid out before the room behind it was built has no target, and a
## door without a target never fires. The map knows the neighbour now, so the
## door is finished here, in memory only - the room file is left exactly as the
## author saved it.
func resolve_door_targets() -> void:
	if world == null or room_exits.is_empty():
		return
	var own:Vector2i = map_cell_of_room(room_id)
	if own.x < 0:
		return
	for value:Variant in room_exits:
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		if str(doorway.get("to", "")) != "":
			continue
		var side:String = str(doorway.get("side", ""))
		var cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		if cell.x < 0 or side == "":
			continue
		var neighbour:Dictionary = level_library.neighbor_room(world_map_rooms, own, side)
		if neighbour.is_empty():
			continue
		var target_id:String = str(neighbour.get("id", ""))
		var target_data:Dictionary = level_library.load_world_room(target_id)
		if target_data.is_empty():
			continue
		doorway["to"] = target_id
		doorway["at"] = level_library.door_entry_cell(target_data, side, cell)
		world_log("door " + side + " at " + str(cell) + " -> " + target_id)

func open_socket_cells(cells:Array) -> void:
	for cell:Vector2i in cells:
		if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
			continue
		GRID[cell.y][cell.x] = G.EMPTY_CELL
		PATH_GRID[cell.y][cell.x] = G.EMPTY_CELL
		Stage_TILES.erase_cell(cell + room_origin)

func update_weapon_charges(delta:float) -> void:
	if freeze_charges >= FREEZE_CHARGES_MAX:
		return
	freeze_recharge = maxf(freeze_recharge - delta, 0.0)
	if freeze_recharge <= 0.0:
		freeze_charges = FREEZE_CHARGES_MAX

## A gun may say no before the trigger is pulled: the freeze gun is out of
## charges, the rest always shoot.
func can_fire_weapon(weapon:String) -> bool:
	if weapon == Weapons_class.FREEZE:
		return freeze_charges > 0
	return true

func spend_weapon_shot(weapon:String) -> void:
	if weapon != Weapons_class.FREEZE:
		return
	freeze_charges = maxi(freeze_charges - 1, 0)
	if freeze_recharge <= 0.0:
		freeze_recharge = FREEZE_RECHARGE_SECONDS

func update_world_timers(delta:float) -> void:
	entry_grace = maxf(entry_grace - delta, 0.0)
	transition_lock = maxf(transition_lock - delta, 0.0)

# Once per frame: the hero standing in a doorway, on a pile of keys or on a
# socket, or under a save point. Returns true when the frame was spent on
# that (a transition started, a window opened).
func update_world_room_state() -> bool:
	if room_busy or flow_busy or not is_instance_valid(Player_link):
		return false
	discover_hero_screen()
	var cell:Vector2i = Vector2i(Player_link.xi, Player_link.yi)
	# Step off the save point before it may open again.
	if save_lock and cell != save_cell:
		save_lock = false
	if Player_link.x_offset == 0 and Player_link.y_offset == 0:
		# Keys lying in the room.
		for index:int in range(room_crystals.size() - 1, -1, -1):
			var crystal:Dictionary = room_crystals[index]
			if crystal.cell != cell:
				continue
			if world != null:
				world.add_crystal(str(crystal.color))
			var node:Variant = crystal.node
			if node is Node2D and is_instance_valid(node):
				(node as Node2D).queue_free()
			room_crystals.remove_at(index)
			music.play_sfx("get_gold")
			update_world_hud()
		# Sockets: a crystal of the matching colour opens the way.
		for socket:Dictionary in room_sockets:
			if socket.cell != cell or world == null:
				continue
			if not world.socket_colour_available(str(socket.color)):
				continue
			if not world.use_crystal(room_id, str(socket.color)):
				continue
			open_socket_cells(socket.opens)
			var socket_node:Variant = socket.node
			if socket_node is Node2D and is_instance_valid(socket_node):
				(socket_node as Node2D).queue_free()
			music.play_sfx("get_gold")
			update_world_hud()
			break
		# A weapon lying in the room: taken like gold, kept only from a save.
		for index:int in range(room_weapon_items.size() - 1, -1, -1):
			var item:Dictionary = room_weapon_items[index]
			if item.cell != cell or world == null:
				continue
			var weapon_id:String = str(item.weapon)
			if world.has_weapon(weapon_id):
				continue
			# A found gun goes into the kit and nothing more: what the hero
			# carries is his own choice, made in the pause INVENTORY, so the
			# frames in the room never change under his feet.
			world.add_weapon(weapon_id)
			var item_node:Variant = item.node
			if item_node is Node2D and is_instance_valid(item_node):
				# The altar dims down and takes itself away; nothing pops.
				if item_node.has_method("take"):
					item_node.take()
				else:
					(item_node as Node2D).queue_free()
			room_weapon_items.remove_at(index)
			music.play_sfx("get_gold", 0)
			update_world_hud()
			world_log("weapon " + weapon_id)
			return true
		# Save point under the feet: the window freezes the room.
		if not save_lock and transition_lock <= 0.0 and save_cell == cell:
			open_world_save_prompt()
			return true
	# Step off the cell the doorway dropped him on: the direction he used has
	# to be released once, then the doors are live again.
	if cell != door_entry_cell:
		door_entry_cell = Vector2i(-999, -999)
		door_armed = true
	# The latch: let go of every direction once after a doorway.
	if not door_armed:
		var holding:bool = G.FLAGS.LEFT != 0 or G.FLAGS.RIGHT != 0 or G.FLAGS.UP != 0 or G.FLAGS.DOWN != 0
		if not holding or cell != door_entry_cell:
			door_armed = true
	# Doorways: the hero has to walk his own centre over the edge the door
	# opens to. Standing in the middle of the cell is not the way out - the
	# way out is the edge, exactly like a NES room change.
	if transition_lock > 0.0:
		return false
	for exit:Variant in room_exits:
		if not exit is Dictionary:
			continue
		var doorway:Dictionary = exit
		if not door_armed:
			continue
		var door_cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		# The hero may stand one cell past the doorway when it is a ladder that
		# runs on into the frame, so the cell alone never decides - only the
		# centre and the held direction do. The console line is what helps the
		# author when a door stays silent.
		var at_door_column:bool = cell.x == door_cell.x and absi(cell.y - door_cell.y) <= 1
		var target:String = str(doorway.get("to", ""))
		if target == "":
			if at_door_column and door_probe_cell != cell:
				door_probe_cell = cell
				world_log("door " + str(doorway.get("side", "")) + " at " + str(door_cell) + " has no room behind it - build the neighbour and save both")
			continue
		if not hero_center_past_door(doorway, cell):
			if at_door_column and door_probe_cell != cell:
				door_probe_cell = cell
				world_log("door " + str(doorway.get("side", "")) + " at " + str(door_cell) + " -> " + target + " waiting: centre=" + str(Player_link.position) + " down=" + str(G.FLAGS.DOWN) + " up=" + str(G.FLAGS.UP) + " left=" + str(G.FLAGS.LEFT) + " right=" + str(G.FLAGS.RIGHT) + " x_off=" + str(Player_link.x_offset) + " y_off=" + str(Player_link.y_offset))
			continue
		door_probe_cell = Vector2i(-999, -999)
		var at:Vector2i = WorldState_class.cell_from_array(doorway.get("at", []), Vector2i(-1, -1))
		var facing:int = 1
		match str(doorway.get("side", "east")):
			"west":
				facing = -1
			"east":
				facing = 1
			_:
				facing = Player_link.face_dir
		cross_door(target, at, str(doorway.get("side", "")), facing)
		return true
	return false

# The hero's own centre has to walk into the doorway and press on, the way a
# NES room is left: the tile's far edge is the exit. A door in the outer column
# cannot be walked past - the room ends there - so there the furthest his centre
# can go (the middle of the tile) is the exit, and he still has to hold the
# direction: dropping into a doorway never fires it.
func hero_center_past_door(doorway:Dictionary, hero_cell:Vector2i) -> bool:
	if not is_instance_valid(Player_link):
		return false
	var door_cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
	if door_cell.x < 0 or door_cell.y < 0:
		return false
	var side:String = str(doorway.get("side", ""))
	var centre:Vector2 = Player_link.position
	var half:float = float(G.Box_hW)
	match side:
		"east":
			if hero_cell.y != door_cell.y or Player_link.y_offset != 0:
				return false
			if G.FLAGS.RIGHT <= 0:
				return false
			return centre.x >= _door_edge(door_cell, side, half)
		"west":
			if hero_cell.y != door_cell.y or Player_link.y_offset != 0:
				return false
			if G.FLAGS.LEFT >= 0:
				return false
			return centre.x <= _door_edge(door_cell, side, half)
		"south":
			if hero_cell.x != door_cell.x or Player_link.x_offset != 0:
				return false
			if G.FLAGS.DOWN <= 0:
				return false
			return centre.y >= _door_edge(door_cell, side, half)
		"north":
			if hero_cell.x != door_cell.x or Player_link.x_offset != 0:
				return false
			if G.FLAGS.UP >= 0:
				return false
			return centre.y <= _door_edge(door_cell, side, half)
	return false

# The line the hero's centre has to reach: the far edge of the doorway tile,
# or - when the room itself ends there - the middle of the tile, which is as
# far as the room lets him walk.
func _door_edge(door_cell:Vector2i, side:String, half:float) -> float:
	var box:float = float(G.Box_W)
	match side:
		"east":
			if cell_is_free_for_hero(Vector2i(door_cell.x + 1, door_cell.y)):
				return float((door_cell.x + 1) * G.Box_W)
			return float(door_cell.x * G.Box_W) + half
		"west":
			if cell_is_free_for_hero(Vector2i(door_cell.x - 1, door_cell.y)):
				return float(door_cell.x * G.Box_W)
			return float(door_cell.x * G.Box_W) + half
		"south":
			if cell_is_free_for_hero(Vector2i(door_cell.x, door_cell.y + 1)):
				return float((door_cell.y + 1) * G.Box_W)
			return float(door_cell.y * G.Box_W) + half
		"north":
			if cell_is_free_for_hero(Vector2i(door_cell.x, door_cell.y - 1)):
				return float(door_cell.y * G.Box_W)
			return float(door_cell.y * G.Box_W) + half
	return float(door_cell.x * G.Box_W) + half

# Rooms without a map cell (old files, quick tests) go into a single row so
# the map still has something to draw.
func park_rooms_without_map_cell() -> void:
	LevelLibrary.park_map_rooms(world_map_rooms)

# The map opens one screen at a time: the screen the hero stands in right
# now. Walking to the far corner of a room reveals the rest of it.
func discover_hero_screen() -> void:
	if world == null or not is_instance_valid(Player_link):
		return
	var screen:Vector2i = WorldState_class.screen_of(Vector2i(Player_link.xi, Player_link.yi))
	if world.discover(room_id, screen):
		update_world_hud()
		world_log("discovered " + room_id + " screen " + str(screen) + " map=" + str(world.map_percent()) + "%")

func update_world_hud() -> void:
	if is_instance_valid(world_hud) and world != null:
		world_hud.refresh(world, room_id)

# ---------------- saving ----------------

func open_world_save_prompt() -> void:
	if not is_instance_valid(world_hud) or world == null:
		return
	gameplay_active = false
	world_hud.open_save()

func on_world_save_confirmed() -> void:
	if world != null and is_instance_valid(Player_link):
		world.room = room_id
		world.at = Vector2i(Player_link.xi, Player_link.yi)
		world.checkpoint_room = room_id
		world.checkpoint_at = save_cell if save_cell != Vector2i(-1, -1) else world.at
		var written:bool = world.write_save()
		if is_instance_valid(world_hud):
			world_hud.flash_message("GAME SAVED" if written else "SAVE FAILED")
	save_lock = true
	gameplay_active = true
	pause_input_lock = 0.2

func on_world_save_cancelled() -> void:
	save_lock = true
	gameplay_active = true
	pause_input_lock = 0.2

# ---------------- death ----------------

# Death rolls the world back to the last save room: everything gathered
# since then is lost, exactly like the real thing.
func finish_world_death() -> void:
	await fade_to(1.0)
	if world == null:
		flow_busy = false
		return
	# A sandbox run never wrote a file: the checkpoint in memory is the room
	# the designer opened.
	var reloaded:bool = false if world.no_save else world.load_save()
	if not reloaded and not world.no_save:
		var start:Dictionary = level_library.world_start(world.world)
		if not start.is_empty():
			world.begin_new(world.world, str(start.room), start.at)
	var checkpoint:Array = world.checkpoint()
	var target_room:String = str(checkpoint[0])
	var target_at:Vector2i = checkpoint[1]
	room_busy = false
	await enter_room(target_room, target_at, 1, true)
	# The hero wakes up on the save point itself: it must not open its
	# window again until he steps off and comes back.
	save_lock = true
	# The death sequence stopped the room theme: bring it back with the
	# room the checkpoint stands in.
	music.play_observe()
	await fade_to(0.0)
	flow_busy = false
