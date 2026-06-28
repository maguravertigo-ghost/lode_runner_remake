## Base class for all of Characters
class_name Bot_class
extends Character_class

# params~
var gold_pocket:int = 1#G.ZERO

var is_empty_cell:bool = false

# methods~
func _ready() -> void:
	#state = undefined
	move_speed = 1
	fall_speed = 1

	ANIM.Body_link = Body
	
	ANIM.ADD_Anim_Layer(_idle, 0, 1, 2.0)	  # 8 кадров/сек
	ANIM.ADD_Anim_Layer(_walk_floor, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_walk_ladder, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_walk_tube, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_falling, 0, 3, 10.0)
	ANIM.ADD_Anim_Layer(_trapped, 0, 0, 1.0, true)
	ANIM.ADD_Anim_Layer(_respawn, 0, 3, 10.0, true)
	ANIM.ADD_Anim_Layer(_die, 0, 3, 10.0, true)
	
	ANIM.switch(_idle)

func _process(delta: float) -> void:
	# Считываем направления из глобальных флагов (установленных Controls_HUD)
	if state == STATE_DIE:
		#prints("state == STATE_DIE ~ ", ANIM.anim_speed)
		ANIM.process(delta)
		if ANIM.anim_speed == 0:
			# respawn at random position~
			if is_empty_cell == false:
				var random_xi:int = randi_range(G.Columns - 5, G.Columns - 2)
				var respawn_inex_vec:Vector2i
				respawn_inex_vec = Vector2i(random_xi, 0)
				var get_cell_val:int = G.GAME.GRID[0][random_xi]
				if get_cell_val == G.EMPTY_CELL:
					is_empty_cell = true
					G.GAME.GRID[yi][xi] = G.Tile.BRICKS
					var new_position_vec:Vector2i = G.GAME.get_position_from_GRID_indexes(respawn_inex_vec)
					setup(new_position_vec.x, new_position_vec.y, respawn_inex_vec.x, respawn_inex_vec.y)
					enter_state(STATE_RESPAWN)
		return
	else:
		if state == STATE_TRAPPED:
			#if ANIM.anim_speed == 0:
				#enter_state(STATE_DIE)
				#is_empty_cell = false
			return
		else:
			if state == STATE_RESPAWN:
				ANIM.process(delta)
				if ANIM.anim_speed == 0:
					enter_state(STATE_FALLING)
				return
	
	x_dir = G.FLAGS.RIGHT + G.FLAGS.LEFT   # -1, 0, +1
	y_dir = G.FLAGS.DOWN + G.FLAGS.UP       # -1, 0, +1
	
	if x_dir != 0:
		face_dir = -x_dir
		Body.scale.x = face_dir
	
	# Вызываем базовый метод движения
	move(delta)
