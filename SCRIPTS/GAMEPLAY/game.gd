## Game data container / contain methods to manage levels/player data
class_name Game_class
extends Node

# params~

@export var Stage_TILES:TileMapLayer
@export var Game_Window:Panel
@export var CAM_link:CAMERA_class

@export var pixel_font:PixelFont

var LEVEL:int = 1

var LIVES:int = 99
var GOLD_TOTAL:int = 0
var BOT_TOTAL:int = 0

var SCORE:int = G.ZERO # ???

var GRID:Array[PackedInt32Array] = []
var GOLD_GRID:Array[PackedInt32Array] = []

var Tile_names:Array
var State_names:Array

var Player_link:Hero_class
var BOTS_ARR:Array[Bot_class]
var GOLD_ARR:Array = []

# methods~
func _ready() -> void:
	# ~
	G.GAME = self
	G.CAM = CAM_link
	
	# tile Names~
	Tile_names = G.Tile.keys()
	State_names = Character_class.States.keys()
	
	GOLD_TOTAL = 0
	BOT_TOTAL = 0
	
	# init level~
	Init_Stage()
	
	G.GAME.update_hud(LIVES, 0, GOLD_TOTAL, BOT_TOTAL)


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
				create_BOT_Character(CELL_Index_vec)
				
				BOT_TOTAL += 1
			G.Tile.GOLD:
				GRID[CELL_Index_vec.y][CELL_Index_vec.x] = -1
				var Gold_object:Object_class = create_Object(CELL_Index_vec)
				Gold_object.Body.play("gold")
				GOLD_ARR.push_back(Gold_object)
				
				GOLD_GRID[CELL_Index_vec.y][CELL_Index_vec.x] = 6
				
				GOLD_TOTAL += 1
			G.Tile.LADDER:
				var Ladder_object:Object_class = create_Object(CELL_Index_vec)
				Ladder_object.Body.play("ladder")
		
	#prints("GRID : ", GRID)
	prints("clear_GRID( GOLD_GRID ) : ", GOLD_GRID)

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
	
	G.Player = Player_link # transfer player link to global
	
	pass

func create_BOT_Character(param_Index_vec:Vector2i) -> void:
	Stage_TILES.erase_cell(param_Index_vec)
	
	var BOT_link:Bot_class = G.BOT_SRC.instantiate()
	BOT_link.position = get_position_from_GRID_indexes(param_Index_vec)
	BOT_link.Body.play("walk_floor")
	G.CAM.add_child(BOT_link)
	
	BOTS_ARR.push_back(BOT_link)

func create_Object(param_Index_vec:Vector2i) -> Object_class:
	Stage_TILES.erase_cell(param_Index_vec)
	
	var Object_link:Object_class = G.Object_SRC.instantiate()
	Object_link.position = get_position_from_GRID_indexes(param_Index_vec)
	G.CAM.add_child(Object_link)
	
	return Object_link
	
