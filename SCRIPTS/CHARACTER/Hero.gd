class_name Hero_class
extends Character_class


var GOLD_collected:int = 0

var shot_delay_MAX:int = 10
var shot_delay:int = 0
var shot_ready:bool = true

var after_shot_delay_MAX:int = 14
var after_shot_delay:int = 0

var TEMP_STATE:int
var exit_climbing:bool = false
var exit_climb_pixels:int = 0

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
	if state == STATE_WINNER:
		ANIM.process(delta)
		return
	if exit_climbing:
		process_exit_climb(delta)
		return
	if G.GAME.exit_ready and state == STATE_WALK_LADDER and yi == 0 and xi == G.GAME.Secret_Ladder_index_vec.x and x_offset == 0 and y_offset == 0 and current_cell == G.Tile.LADDER and G.FLAGS.UP < 0:
		exit_climbing = true
		exit_climb_pixels = 0
		enter_state(STATE_WALK_LADDER)
		return
	# A successful shot owns movement until both the animation and alignment
	# are finished. Held direction/action keys are ignored during this state.
	if state == STATE_SHOOT:
		process_shot(delta)
		return

	if not shot_ready:
		shot_delay = maxi(shot_delay - 1, 0)
		if shot_delay == 0:
			shot_ready = true

	if state != STATE_FALLING:
		var shoot_dir:int = G.FLAGS.ACTION_LEFT + G.FLAGS.ACTION_RIGHT
		if shot_ready and shoot_dir != 0 and try_start_shot(shoot_dir):
			return

		x_dir = G.FLAGS.RIGHT + G.FLAGS.LEFT
		y_dir = G.FLAGS.DOWN + G.FLAGS.UP
		if x_dir != 0:
			face_dir = x_dir
			Body.scale.x = -face_dir

	move(delta)
	G.CAM.update_position()

func try_start_shot(shoot_dir:int) -> bool:
	if state != STATE_IDLE and state != STATE_WALK_FLOOR:
		return false
	var next_xi:int = xi + shoot_dir
	var low_yi:int = yi + 1
	if next_xi < 0 or next_xi >= G.Columns or yi < 0 or low_yi >= G.Rows:
		return false
	if G.GAME.GRID[low_yi][next_xi] != G.Tile.BRICKS:
		return false
	if G.GAME.GRID[yi][next_xi] >= G.Tile.PIT or G.GAME.GOLD_GRID[yi][next_xi] != 0:
		return false
	if not G.GAME.Make_Hole_in_the_floor(Vector2i(next_xi, low_yi)):
		return false

	face_dir = shoot_dir
	Body.scale.x = -face_dir
	TEMP_STATE = state
	x_dir = 0
	y_dir = 0
	shot_ready = false
	after_shot_delay = after_shot_delay_MAX
	enter_state(STATE_SHOOT)
	return true

func process_shot(delta:float) -> void:
	ANIM.process(delta)
	if after_shot_delay > 0:
		after_shot_delay -= 1

	# Match the normal movement's step size and cadence, without overshooting.
	if movement_delay > 0:
		movement_delay -= 1
	else:
		movement_delay = 1
		x_offset = int(move_toward(x_offset, 0, move_speed))
		y_offset = int(move_toward(y_offset, 0, move_speed))
	position.x = x + x_offset
	position.y = y + y_offset
	G.CAM.update_position()

	if x_offset == 0 and y_offset == 0 and after_shot_delay == 0 and ANIM.anim_speed == 0:
		enter_state(TEMP_STATE)
		ANIM.pause()
		shot_delay = shot_delay_MAX
		if shot_delay == 0:
			shot_ready = true

# The extra rung lies outside the array-backed room. Climb it without using a
# negative grid index, then stop at its center for the future intermission.
func process_exit_climb(delta:float) -> void:
	ANIM.process(delta)
	if movement_delay > 0:
		movement_delay -= 1
	else:
		movement_delay = 1
		exit_climb_pixels = mini(exit_climb_pixels + move_speed, G.Box_W)
		position.y = y - exit_climb_pixels
	G.CAM.update_position()
	if exit_climb_pixels >= G.Box_W:
		exit_climbing = false
		enter_state(STATE_WINNER)
		G.GAME.finish_level_exit()
