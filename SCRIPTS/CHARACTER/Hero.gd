class_name Hero_class
extends Character_class


var playable:bool = true
var GOLD_collected:int = 0

var shot_delay_MAX:int = 30
var shot_delay:int = 0

# ------------------------------------------------
# Ввод с клавиатуры или джойстика
# ------------------------------------------------
func _ready() -> void:
	ANIM.Body_link = Body
	
	ANIM.ADD_Anim_Layer(_idle, 0, 1, 2.0)	  # 8 кадров/сек
	ANIM.ADD_Anim_Layer(_walk_floor, 0, 3, 18.0)
	ANIM.ADD_Anim_Layer(_walk_ladder, 0, 3, 16.0)
	ANIM.ADD_Anim_Layer(_walk_tube, 0, 3, 16.0)
	ANIM.ADD_Anim_Layer(_falling, 0, 3, 14.0)
	ANIM.ADD_Anim_Layer(_shoot, 0, 1, 10.0, true)
	ANIM.ADD_Anim_Layer(_die, 0, 7, 8.0, true)
	ANIM.ADD_Anim_Layer(_winner, 0, 3, 8.0)
	
	ANIM.switch(_idle)

func _process(delta: float) -> void:
	# Считываем направления из глобальных флагов (установленных Controls_HUD)
	x_dir = G.FLAGS.RIGHT + G.FLAGS.LEFT   # -1, 0, +1
	y_dir = G.FLAGS.DOWN + G.FLAGS.UP       # -1, 0, +1

	# Если мы нажали горизонтальную клавишу – обновляем face_dir (взгляд)
	if state == STATE_FALLING:
		pass
	else:
		if x_dir != 0:
			face_dir = x_dir
			Body.scale.x = -face_dir   # зеркалируем спрайт
	
	if state == STATE_SHOOT:
		# operate in shoot state~
		if x_offset == 0:
			pass
		else:
			if x_offset > 0:
				x_offset -= 1
			else:
				x_offset += 1
		
		shot_delay -= 1
		if shot_delay == 0:
			state = STATE_IDLE
	else:
		if state == STATE_WALK_TUBE:
			pass
		else:
			if shot_delay > 0:
				return
			
			var shoot_dir:int = G.FLAGS.ACTION_LEFT + G.FLAGS.ACTION_RIGHT
			if shoot_dir == 0:
				pass
			else:
				var check_shoot_index_vec:Vector2i = Vector2i(xi + shoot_dir, yi + 1)
				var shoot_target_cell:int = G.GAME.GRID[check_shoot_index_vec.y][check_shoot_index_vec.x]
				if shoot_target_cell == G.Tile.BRICKS:
					# there is a brick tile~ check if it's available to be shot
					#prints("BRICKS")
					# check further - if there's some other stuff (Bricks/Gold)
					var on_top_cell_val:int = G.GAME.GRID[check_shoot_index_vec.y - 1][check_shoot_index_vec.x]
					if on_top_cell_val == G.EMPTY_CELL:
						# check for gold there~
						#prints("EMPTY_CELL")
						var gold_grid_cell_val:int = G.GAME.GOLD_GRID[check_shoot_index_vec.y - 1][check_shoot_index_vec.x]
						if gold_grid_cell_val == 0:
							#prints("shoot")
							
							face_dir = shoot_dir
							Body.scale.x = -face_dir   # зеркалируем спрайт
							enter_state(STATE_SHOOT)
							
							shot_delay = shot_delay_MAX
							
							G.GAME.Make_Hole_in_the_floor(check_shoot_index_vec)
							
							return
				
				#if state == STATE_IDLE or state == STATE_IDLE
	
	# Вызываем базовый метод движения
	move(delta)

	# После движения обновляем камеру (если нужно)
	G.CAM.update_position()
