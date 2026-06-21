## Base class for all of Characters
class_name Character_class
extends Node2D

# params~
@export var Body:AnimatedSprite2D

var EMPTY_CELL:int = G.N_ONE

var undefined:int = G.N_ONE

enum States{ NONE, IDLE, WALK_FLOOR, WALK_LADDER, WALK_TUBE, FALLING, SHOOT, DIE, WINNER }

var idle:int = 1
var walk_floor:int = 2
var walk_ladder:int = 3
var walk_tube:int = 4
var falling:int = 5
var shoot:int = 6
var die:int = 7
var winner:int = 8

var state:int

# cell data~
var current_cell_value:String

var current_cell:int

# coordinate space~
var x:int
var y:int

var x_offset:int = G.ZERO
var y_offset:int = G.ZERO

var xi:int = G.N_ONE
var yi:int = G.N_ONE

# flags and face DIR~
var x_DIR:int = 0
var y_DIR:int = 0

var face_DIR:int = G.N_ONE

# check flags~
var is_moving_X:bool = false
var is_moving_Y:bool = false
var moving_summ_X:int = G.ZERO
var moving_summ_Y:int = G.ZERO

var can_walk_floor:bool = false
var can_walk_ladder:bool = false
var can_walk_tube:bool = false

var at_center_of_cell:bool = false

# animation
var ANIM:Animation_class

# constructor~
func _init() -> void:
	ANIM = Animation_class.new()

# methods~
static func set_x_and_y_position(pram_Character:Character_class, pram_new_x:int, pram_new_y:int) -> void:
	pram_Character.x = pram_new_x
	pram_Character.y = pram_new_y
	var x_pos:int = int(pram_new_x) - G.Box_hW
	var y_pos:int = int(pram_new_y) - G.Box_hW
	pram_Character.xi = x_pos / G.Box_W
	pram_Character.yi = y_pos / G.Box_W
	
	pram_Character.current_cell = G.GAME.GRID[pram_Character.yi][pram_Character.xi]
	pram_Character.current_cell_value = G.cell_value_to_String(pram_Character.current_cell)

static func change_face_DIR(pram_Character:Character_class, param_x_DIR:int) -> void: # face_DIR
	if pram_Character.face_DIR == param_x_DIR: return
	
	pram_Character.face_DIR = param_x_DIR
	if param_x_DIR > G.ZERO:
		pram_Character.Body.scale.x = G.N_ONE
	else:
		pram_Character.Body.scale.x = G.ONE

static func get_str_state(pram_Character:Character_class) -> String:
	var state_str:String = G.GAME.State_names[pram_Character.state]
	
	return state_str

static func update_current_cell(pram_Character:Character_class) -> void:
	pram_Character.current_cell = G.GAME.GRID[pram_Character.yi][pram_Character.xi]
	pram_Character.current_cell_value = G.cell_value_to_String(pram_Character.current_cell)

static func check_for_falling(pram_Character:Character_class) -> void:
	if pram_Character.current_cell == G.EMPTY_CELL:
		# check if falling~
		var underfeet_cell:int = G.GAME.GRID[pram_Character.yi + G.ONE][pram_Character.xi]
		if underfeet_cell < G.Tile.LADDER:
			# start falling~
			pram_Character.state = pram_Character.falling
			pram_Character.Body.play("falling")
			
