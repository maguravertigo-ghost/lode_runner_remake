class_name Hero_class
extends Character_class


var GOLD_collected:int = 0

var shot_delay_MAX:int = 10
var shot_delay:int = 0

var after_shot_delay_MAX:int = 14
var after_shot_delay:int = 0

var TEMP_STATE:int

# ------------------------------------------------
# Ввод с клавиатуры или джойстика
# ------------------------------------------------
func _ready() -> void:
	playable = true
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
	# we have to divide states on - that is not have to use the x/y-dir - auto and manual~
	
	if after_shot_delay > 0:
		after_shot_delay -= 1
	
	if state == STATE_FALLING:
		pass
	else:
		# shoot event~
		if state == STATE_SHOOT:
			# operate in shoot state~
			if x_offset == 0:
				pass
			else:
				if x_offset > 0:
					x_offset -= 1
				else:
					x_offset += 1
			if y_offset == 0:
				pass
			else:
				if y_offset > 0:
					y_offset -= 1
				else:
					y_offset += 1
			
			# return to usual state~
			if after_shot_delay == 0:
				state = TEMP_STATE
				if state == STATE_IDLE:
					ANIM.pause()
				else:
					if state == STATE_WALK_FLOOR:
						ANIM.pause()
					else:
						ANIM.pause()
			
			position.x = x + x_offset
			position.y = y + y_offset
			
			G.CAM.update_position() # После движения обновляем камеру (если нужно)
			return
		else:
			# check shoot conditions~
			# start shooting~
			
			if shot_delay > 0: # can't shoot~
				shot_delay -= 1
				pass
			else:
				var shoot_dir:int = G.FLAGS.ACTION_LEFT + G.FLAGS.ACTION_RIGHT
				if shoot_dir == 0: # wrong buttons press or nothing is pressed
					pass
				else:
					# to shoot the brick(floor) - we must:
					# stand on the ground~
					# cell in shoot_target_cell must be a G.Tile.BRICKS (brick tile - visually)
					# cell over (above: yi-1) shoot_target_cell: must be EMPTY_CELL
					# cell over (above: yi-1) shoot_target_cell: can'tbe GOLD
					# when Player shoots - he shifts - if dist between shoot_target_cell and player cell (xi, yi)
					
					var next_xi:int = xi + shoot_dir
					var current_yi:int = yi
					var low_yi:int = yi + 1
					
					var shoot_target_cell:int = G.GAME.GRID[ low_yi ][ next_xi ]
					if shoot_target_cell == G.Tile.BRICKS:
						# there is a brick tile~ check if it's available to be shot
						#prints("BRICKS")
						# check further - if there's some other stuff (Bricks/Gold)
						var on_top_cell_val:int = G.GAME.GRID[ current_yi ][ next_xi ]
						if on_top_cell_val < G.Tile.PIT:
							# check for gold there~
							#prints("EMPTY_CELL")
							var gold_grid_cell_val:int = G.GAME.GOLD_GRID[ current_yi ][ next_xi ]
							if gold_grid_cell_val == 0:
								var sh_x_pos:int = next_xi * G.Box_W + G.Box_hW
								var dist:int = abs(sh_x_pos - position.x)
								
								face_dir = shoot_dir
								
								prints("shoot : sh_x_pos : ", sh_x_pos, " / position.x : ", position.x ," / dist : ", dist)
								#prints("shoot : shoot_dir : ", shoot_dir, " / dist : ", dist ," / face_dir : ", face_dir)
								
								Body.scale.x = -face_dir   # зеркалируем спрайтa 
								
								TEMP_STATE = state
								state = STATE_SHOOT
								if TEMP_STATE == STATE_IDLE:
									ANIM.switch(_shoot)
								else:
									if TEMP_STATE == STATE_WALK_FLOOR:
										ANIM.switch(_shoot)
									else:
										ANIM.pause()
								
								shot_delay = shot_delay_MAX
								
								G.GAME.Make_Hole_in_the_floor( Vector2i(next_xi, low_yi) )
								
								after_shot_delay = after_shot_delay_MAX
								
								return
							
							#if state == STATE_IDLE or state == STATE_IDLE
			
			# Считываем направления из глобальных флагов (установленных Controls_HUD)
			x_dir = G.FLAGS.RIGHT + G.FLAGS.LEFT   # -1, 0, +1
			y_dir = G.FLAGS.DOWN + G.FLAGS.UP       # -1, 0, +1

			# Если мы нажали горизонтальную клавишу – обновляем face_dir (взгляд)
			if x_dir != 0:
				face_dir = x_dir
				Body.scale.x = -face_dir   # зеркалируем спрайт
			
			if state != STATE_SHOOT:
				if Body.animation == _shoot:
					if state == STATE_WALK_FLOOR:
						ANIM.switch(_walk_floor)
	
	move(delta) # Вызываем базовый метод движения
	G.CAM.update_position() # После движения обновляем камеру (если нужно)
