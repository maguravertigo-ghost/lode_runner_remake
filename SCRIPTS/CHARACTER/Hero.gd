class_name Hero_class
extends Character_class


var GOLD_collected:int = 0

var shot_delay_MAX:int = 10
var shot_delay:int = 0
var shot_ready:bool = true
# What the hero carries. The disintegrator digs the floor; every other gun
# changes the frames and what a shot does (see Weapons_class).
var weapon:String = Weapons_class.DISINTEGRATOR
# A ray gun is held, not fired again: the trigger starts the beam, keeping it
# down drags the block, letting go drops the beam and returns to idle.
var beam_active:bool = false
var beam_way:int = 0
var beam_time:float = 0.0
var beam_cooldown:float = 0.0
# No short taps: a beam lives at least this long, and the next one waits.
const BEAM_MIN_SECONDS:float = 0.30
const BEAM_COOLDOWN_SECONDS:float = 0.30

var after_shot_delay_MAX:int = 14
var after_shot_delay:int = 0

var TEMP_STATE:int
var shot_cell:Vector2i = Vector2i(-1, -1)
var death_wait:float = 0.0
var death_transition_started:bool = false

# Head-support grace: a bot's head that just stepped aside keeps the hero
# standing for a moment instead of flickering the fall state (the endless
# bounce bug). Plain ledges skip the grace and drop at once.
const HEAD_SUPPORT_GRACE:float = 0.3
var head_support_time:float = 0.0
# Tracked Y of the falling head being ridden, to follow its real movement.
var ride_head_y:float = -100000.0

# ------------------------------------------------
# Ввод с клавиатуры или джойстика
# ------------------------------------------------
func _ready() -> void:
	playable = true
	ANIM.Body_link = Body
	ANIM.footstep_sfx = true
	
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
	if state == STATE_DIE:
		process_death(delta)
		return
	if not G.GAME.gameplay_active:
		return
	beam_cooldown = maxf(beam_cooldown - delta, 0.0)
	# The held beam owns the hero: no walking, no second shot, no movement.
	if beam_active:
		process_beam(delta)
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

		x_dir = G.FLAGS.LEFT + G.FLAGS.RIGHT
		y_dir = G.FLAGS.DOWN + G.FLAGS.UP
		if x_dir != 0:
			face_dir = x_dir
			Body.scale.x = -face_dir

	# A bot's head is a one-way platform. Keep standing on it while it is
	# under the feet; a falling head carries the hero down like a moving
	# platform (a ride has no fall state and no fall sounds). A head that
	# just stepped aside gets a short grace before gravity returns -
	# without it shuffling bots under the feet bounce the hero in an
	# endless fall-land loop. A plain ledge still drops him at once.
	if state == STATE_IDLE or state == STATE_WALK_FLOOR:
		if current_cell <= G.Tile.PIT:
			var head_bot:Bot_class = G.GAME.bot_head_at(Vector2i(xi, yi + 1))
			var riding:bool = head_bot != null and head_bot.state == Character_class.STATE_FALLING and x_dir == 0 and x_offset == 0
			# A started ride continues even mid-cell; it only begins while
			# the hero stands clean on the head.
			if riding and (ride_head_y > -99999.0 or y_offset == 0):
				head_support_time = HEAD_SUPPORT_GRACE
				# Follow the head by exactly the distance it travels:
				# the bot's fall ticks every other frame, so adding its
				# fall speed every frame would sink the hero into the head.
				if ride_head_y > -99999.0:
					var drop:int = int(head_bot.position.y - ride_head_y)
					if drop > 0:
						y_offset += drop
						if y_offset >= G.Box_W:
							yi += 1
							y += G.Box_W
							y_offset -= G.Box_W
							update_cell_info()
						position.y = y + y_offset
				ride_head_y = head_bot.position.y
			else:
				ride_head_y = -100000.0
				if y_offset == 0:
					if hero_supported_below():
						if head_bot != null:
							head_support_time = HEAD_SUPPORT_GRACE
					elif x_offset == 0:
						if head_support_time > 0.0:
							head_support_time -= delta
						else:
							enter_state(STATE_FALLING)

	move(delta)
	# A brick that regenerates around the hero must crush him even when the
	# boundary race at build_Bricks_in_the_floor misses his center: without
	# this a live player can end up standing inside a restored brick.
	var hero_tile:int = G.GAME.GRID[yi][xi]
	if hero_tile == G.Tile.BRICKS or hero_tile == G.Tile.SOLID:
		G.GAME.begin_hero_death()
		return
	if G.GAME.check_hero_bot_collision():
		return
	G.CAM.update_position()
	if G.GAME.exit_ready and yi < G.GAME.visible_top_row and G.GAME.exit_columns.has(xi) and x_offset == 0 and y_offset == 0:
		G.GAME.finish_level_exit()

func begin_death() -> void:
	if beam_active:
		beam_active = false
		beam_time = 0.0
		if is_instance_valid(G.GAME):
			G.GAME.release_beam()
	x_dir = 0
	y_dir = 0
	death_wait = 0.0
	death_transition_started = false
	enter_state(STATE_DIE)

func process_death(delta:float) -> void:
	if death_transition_started:
		return
	if ANIM.anim_speed > 0.0:
		ANIM.process(delta)
		return
	death_wait += delta
	if death_wait >= 1.5:
		death_transition_started = true
		G.GAME.call_deferred("finish_hero_death")

# Normal stand support under the feet: floor, a ladder or win-ladder top,
# a trapped bot or any live bot's head.
func hero_supported_below() -> bool:
	if is_solid_cell(xi, yi + 1):
		return true
	if yi + 1 < G.Rows and G.GAME.GRID[yi + 1][xi] >= G.Tile.LADDER:
		return true
	return G.GAME.trapped_bot_at(Vector2i(xi, yi + 1)) or G.GAME.bot_head_at(Vector2i(xi, yi + 1)) != null

# A ladder shot is allowed only within four pixels above floor level, with
# real brick/concrete or the top of a ladder underneath; no digging sideways
# while hanging in the middle of a ladder.
func ladder_shot_supported() -> bool:
	if xi < 0 or xi >= G.Columns or yi < 0 or yi + 1 >= G.Rows:
		return false
	if y_offset < -4 or y_offset > 0:
		return false
	# A bot's head is a perch too: the championship herding digs a hole
	# right from the bot's head.
	if G.GAME.bot_head_at(Vector2i(xi, yi + 1)) != null:
		return true
	var below:int = G.GAME.GRID[yi + 1][xi]
	if below == G.Tile.BRICKS or below == G.Tile.SOLID:
		return true
	# A rung below is a floor-like perch at feet level: at the ladder top
	# and also inside the ladder, above another rung.
	return below == G.Tile.LADDER

## Take a weapon in hand: the pose set follows, and so does what a shot does.
func set_weapon(id:String) -> void:
	weapon = id if Weapons_class.is_known(id) else Weapons_class.DISINTEGRATOR
	use_gun_frames(Weapons_class.changes_frames(weapon))

func try_start_shot(shoot_dir:int) -> bool:
	# Every gun but the disintegrator shoots the classic way: the hero turns,
	# holds the shoot pose, freezes for the shot delay and slides back to the
	# centre of his cell. A ray gun keeps that pose while the trigger is held.
	if Weapons_class.is_ray(weapon):
		return start_beam(shoot_dir)
	if weapon != Weapons_class.DISINTEGRATOR:
		return start_gun_shot(shoot_dir)
	var ladder_shot:bool = state == STATE_WALK_LADDER or (current_cell == G.Tile.LADDER and state == STATE_IDLE)
	# Hanging on a tube, the hero digs from the bar's edge like on a floor.
	var tube_shot:bool = state == STATE_WALK_TUBE or (current_cell == G.Tile.TUBE and state == STATE_IDLE)
	if state != STATE_IDLE and state != STATE_WALK_FLOOR and state != STATE_WALK_LADDER and state != STATE_WALK_TUBE:
		return false
	if ladder_shot and not ladder_shot_supported():
		return false
	var next_xi:int = xi + shoot_dir
	var low_yi:int = yi + 1
	if next_xi < 0 or next_xi >= G.Columns or yi < 0 or low_yi >= G.Rows:
		return false
	if G.GAME.GRID[low_yi][next_xi] != G.Tile.BRICKS:
		return false
	if G.GAME.GRID[yi][next_xi] >= G.Tile.PIT or G.GAME.GOLD_GRID[yi][next_xi] != 0:
		return false
	# For now only the tube's edge digs: the facing cell must be plain air
	# (no tube, wall or ladder) - an open dug hole reads as air too, so a
	# second hole can be dug under the first one (level 29's two-hole dig).
	# The brick under that air is the dig target.
	if tube_shot and G.GAME.GRID[yi][next_xi] != G.EMPTY_CELL and G.GAME.GRID[yi][next_xi] != G.Tile.TRAP:
		return false
	if not G.GAME.Make_Hole_in_the_floor(Vector2i(next_xi, low_yi)):
		return false

	# The floor shot outranks everything else on the sfx channel.
	G.GAME.music.play_sfx("floor_shoot", 2)
	shot_cell = Vector2i(next_xi, low_yi)
	face_dir = shoot_dir
	Body.scale.x = -face_dir
	TEMP_STATE = state
	x_dir = 0
	y_dir = 0
	shot_ready = false
	after_shot_delay = after_shot_delay_MAX
	enter_state(STATE_SHOOT)
	if tube_shot:
		# Keep the shooting state/timing, but hold the third tube frame.
		ANIM.switch(_walk_tube)
		ANIM.pause()
		ANIM.frame = 2
	elif ladder_shot:
		# Keep the shooting state/timing, but hold the outward-foot frame.
		ANIM.switch(_walk_ladder)
		ANIM.pause()
		ANIM.frame = 1
	return true

## A gun needs a body braced on something: the floor or a ladder. Hanging on a
## tube there is nowhere to plant the shot, so a gun stays silent there.
func gun_shot_supported() -> bool:
	if state == STATE_WALK_TUBE or current_cell == G.Tile.TUBE:
		return false
	return state == STATE_IDLE or state == STATE_WALK_FLOOR or state == STATE_WALK_LADDER

# The muzzle: the edge of the body, the centre plus half a body in the facing
# direction, on the centre line.
func muzzle_point(shoot_dir:int) -> Vector2:
	return position + Vector2(8.0 * float(shoot_dir), 0.0)

## A gun shot: the same stand-still shot as the floor dig, with the shoot pose
## of the gun set. A bullet leaves the muzzle and flies; a ray gun starts the
## held beam instead (see start_beam).
func start_gun_shot(shoot_dir:int) -> bool:
	if not gun_shot_supported():
		return false
	if not is_instance_valid(G.GAME) or not G.GAME.world_mode:
		return false
	if not G.GAME.can_fire_weapon(weapon):
		# Out of charges: the hero still goes through the shooting pose, the
		# same way he does for a beam - only nothing comes out of the gun and
		# nothing is written on the screen.
		face_dir = shoot_dir
		Body.scale.x = -face_dir
		shot_cell = Vector2i(-1, -1)
		TEMP_STATE = state
		x_dir = 0
		y_dir = 0
		shot_ready = false
		after_shot_delay = after_shot_delay_MAX
		enter_state(STATE_SHOOT)
		return true
	face_dir = shoot_dir
	Body.scale.x = -face_dir
	G.GAME.fire_bullet(weapon, muzzle_point(shoot_dir), shoot_dir)
	G.GAME.spend_weapon_shot(weapon)
	G.GAME.music.play_sfx("floor_shoot", 2)
	shot_cell = Vector2i(-1, -1)
	TEMP_STATE = state
	x_dir = 0
	y_dir = 0
	shot_ready = false
	after_shot_delay = after_shot_delay_MAX
	enter_state(STATE_SHOOT)
	return true

## Hold the beam: one press, no repeats while the trigger stays down. The hero
## freezes in the shoot pose (the drag pose) and the game keeps the beam aimed
## from his muzzle; releasing drops it after BEAM_MIN_SECONDS.
func start_beam(shoot_dir:int) -> bool:
	if beam_active or beam_cooldown > 0.0:
		return false
	if not gun_shot_supported():
		return false
	if not is_instance_valid(G.GAME) or not G.GAME.world_mode:
		return false
	face_dir = shoot_dir
	Body.scale.x = -face_dir
	beam_active = true
	beam_way = shoot_dir
	beam_time = 0.0
	shot_cell = Vector2i(-1, -1)
	TEMP_STATE = state
	x_dir = 0
	y_dir = 0
	shot_ready = false
	after_shot_delay = after_shot_delay_MAX
	enter_state(STATE_SHOOT)
	G.GAME.music.play_sfx("floor_shoot", 2)
	G.GAME.hold_beam(weapon, muzzle_point(shoot_dir), shoot_dir)
	return true

func process_beam(delta:float) -> void:
	beam_time += delta
	# The shoot pose plays out and freezes on its last frame: the hero holds
	# the drag, he does not shoot again.
	ANIM.process(delta)
	if after_shot_delay > 0:
		after_shot_delay -= 1
	G.GAME.hold_beam(weapon, muzzle_point(beam_way), beam_way)
	var held:bool = (G.FLAGS.ACTION_LEFT + G.FLAGS.ACTION_RIGHT) == beam_way
	if held or beam_time < BEAM_MIN_SECONDS:
		return
	end_beam()

func end_beam() -> void:
	beam_active = false
	beam_time = 0.0
	beam_cooldown = BEAM_COOLDOWN_SECONDS
	shot_ready = false
	shot_delay = after_shot_delay_MAX
	after_shot_delay = 0
	if is_instance_valid(G.GAME):
		G.GAME.release_beam()
	enter_state(STATE_IDLE)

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

	# The shift to the center still picks up any gold the body overlaps,
	# even though no cell border is crossed. If a pickup sound would clash
	# with the shot sound, the shot wins.
	G.GAME.GOLD_get(self, Vector2i(xi, yi))
	if x_offset > 0:
		G.GAME.GOLD_get(self, Vector2i(xi + 1, yi))
	elif x_offset < 0:
		G.GAME.GOLD_get(self, Vector2i(xi - 1, yi))
	if y_offset > 0:
		G.GAME.GOLD_get(self, Vector2i(xi, yi + 1))
	elif y_offset < 0:
		G.GAME.GOLD_get(self, Vector2i(xi, yi - 1))

	if x_offset == 0 and y_offset == 0 and after_shot_delay == 0 and ANIM.anim_speed == 0 and not G.GAME.dissolving_holes.has(shot_cell):
		# A shot is fired standing still, so the hero comes back to the
		# idle pose - idle frame 0, never a run frame. From there he can
		# start running or shoot again. Only a tube shot returns to the
		# bar grab state: it carries the tube drop mechanics.
		if TEMP_STATE == STATE_WALK_TUBE or current_cell == G.Tile.TUBE:
			enter_state(STATE_WALK_TUBE)
		else:
			enter_state(STATE_IDLE)
		ANIM.pause()
		shot_delay = shot_delay_MAX
		if shot_delay == 0:
			shot_ready = true
