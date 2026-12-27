## Base class for all of Characters
class_name Bot_class
extends Character_class

# params~
var gold_pocket:int = 0
@export var gold_blink_interval:float = 0.25
var gold_blink_timer:float = 0.0
var gold_blink_visible:bool = false
# Gold carrying (asm GUARD_GOLD_TIMER / GUARD_DROP_GOLD): after pickup the bot
# carries the box for 1..29 cell transitions (the original seeds the countdown
# from a free-running mod-29 tick counter), then drops it into the cell he is
# leaving if that cell is empty - otherwise he keeps it and retries at the
# next transition. The bot may then pick the box up again.
var gold_carry_steps:int = 0
var gold_last_cell:Vector2i = Vector2i(-1, -1)
# The home cell of the pile being carried (world mode bookkeeping).
var gold_home_cell:Vector2i = Vector2i(-1, -1)
# World mode: a guard only notices the hero when he comes close. Classic
# stages keep the original global chase - asleep stays false there.
const WAKE_DISTANCE_CELLS:float = 7.0
var asleep:bool = false
# Two-cell ladder dance breaker: the last two step origins and the
# player's cell the last step was taken under. The original's scoring
# flips between adjacent ladder rungs (an authentic loop), and the
# oscillation blocks passages the player cannot lure the bot off. Only a
# real ping-pong (A -> B -> A wanting B again) walks off while the player
# holds position; a plain reversal after a longer path stays allowed.
var step_from:Vector2i = Vector2i(-1, -1)
var step_from_2:Vector2i = Vector2i(-1, -1)
var flip_guard:Vector2i = Vector2i(-1, -1)

var is_empty_cell:bool = false
var waiting_for_bot:bool = false
# The bot (or reservation) this bot is parked on; the deadlock resolver
# walks these links to find wait circles.
var waiting_on:Bot_class = null
# A selected grid step stays active until the bot reaches its cell center.
var ai_target_cell:Vector2i = Vector2i(-1, -1)
var ai_direction:Vector2i = Vector2i.ZERO
@export var detour_wait_seconds:float = 0.6
var queue_wait_time:float = 0.0
var detour_cells:Array[Vector2i] = []
# A body parked at its cell centre with no step planned is a wall in
# practice. The waiter gives its own step up after a longer grace instead
# of freezing behind it forever; the parked bot itself never moves.
var frozen_wait_time:float = 0.0
var frozen_wait_pos:Vector2 = Vector2(-1, -1)
# The freeze gun: a frozen guard stands still in the pose it was caught in.
# The timer only counts down, so a second bullet simply keeps him cold.
var ice_seconds:float = 0.0
const ICE_COLOUR:Color = Color(0.62, 0.86, 1.0)
# Ghost freeze: the guard blinks 0 -> 0.75 -> 0 -> 1.0 and stays on one frame
# the whole time. While he is below full alpha the hero walks straight through.
const ICE_ALPHAS:Array[float] = [0.0, 0.75, 0.0, 1.0]
const ICE_BLINK_SECONDS:float = 0.13
var ice_index:int = 0
var ice_phase:float = 0.0
# A reversal is a continuous slide back to the cell centre: the body has to
# leave the contested cell before it decides again, otherwise two guards
# bounce into each other over and over (the "glued pair" look).
var retracting:bool = false
# Watchdog: a guard that has not left its cell for a long time while the
# ranking wants a step the terrain allows is not "thinking" - a wait state
# lost its partner. It drops every wait and steps again.
@export var stuck_stand_seconds:float = 1.2
# Twice as long and every reservation is ignored for one step: the queue
# and the claims are our own invention (the original engine has none), so a
# guard may walk through them rather than stand forever. Bodies are still
# respected - the target must hold no other bot.
@export var desperate_stand_seconds:float = 2.4
var stuck_time:float = 0.0
var stuck_cell:Vector2i = Vector2i(-1, -1)
# Temporary side step when a falling bot has priority over a ladder user.
var priority_target:Vector2i = Vector2i(-1, -1)
var priority_faller:Bot_class = null

# Bots must never hover: if support disappears (a trapped bot below climbed
# away, a brick phase ended), the walker starts falling instead of freezing.
var unsupported_time:float = 0.0
# A glued pair (overlapping standing bodies) is separated by the loser
# after a short grace, whatever brought the two together.
var glue_time:float = 0.0

# Respawn pulsation (yo-yo): frames run forward to the last one, backward to
# the first, and so on. The bot materializes only when the last frame is
# reached AND its cell is free at that exact moment. The spawn row stays the
# visible top row - the player must always see where a bot reappears.
@export var respawn_frame_seconds:float = 0.1
var respawn_timer:float = 0.0
var respawn_frame_index:int = 0
var respawn_forward:bool = true

# Escape timings can be tuned in the inspector without changing normal movement.
@export var trapped_wait_seconds:float = 0.7
@export var trapped_shake_step_seconds:float = 0.07
@export var escape_pixel_seconds:float = 0.025
# How long a climbing bot keeps asking a body over its hole to move on
# before it forces the issue, and how long it waits for a side cell
# before it simply picks the other side.
@export var escape_clear_seconds:float = 1.2
@export var escape_rechoose_seconds:float = 0.35

enum EscapePhase { WAIT, SHAKE, CLIMB, STEP_OUT }
var escape_phase:EscapePhase = EscapePhase.WAIT
var escape_timer:float = 0.0
# Blocked-by-a-body clock: a bot that just climbed out must never wait for
# another body forever (that is the "one climbed out, the other walked
# through the same cell, both froze" freeze).
var escape_wait_time:float = 0.0
var shake_step:int = 0
var escape_direction:int = 0

func begin_trap_escape() -> void:
	clear_priority_step()
	ai_target_cell = Vector2i(-1, -1)
	ai_direction = Vector2i.ZERO
	G.GAME.clear_bot_step(self)
	detour_cells.clear()
	queue_wait_time = 0.0
	escape_phase = EscapePhase.WAIT
	escape_timer = 0.0
	shake_step = 0
	escape_direction = 0
	ANIM.switch(_falling)
	ANIM.frame = 0
	Body.set_frame_and_progress(0, 0.0)
	ANIM.pause()

func bot_blocks_cell(cell:Vector2i) -> bool:
	var center:Vector2 = G.GAME.get_position_from_GRID_indexes(cell)
	for other:Bot_class in G.GAME.BOTS_ARR:
		if other == self or not is_instance_valid(other):
			continue
		if other.state == STATE_DIE or other.state == STATE_RESPAWN:
			continue
		if absf(other.position.x - center.x) < G.BOT_COLLISION_SIZE and absf(other.position.y - center.y) < G.BOT_COLLISION_SIZE:
			return true
	# A player standing on the bot's head also blocks its ascent.
	if is_instance_valid(G.Player):
		if absf(G.Player.position.x - center.x) < G.Box_W and absf(G.Player.position.y - center.y) < G.Box_W:
			return true
	return false

# The live bot whose body box overlaps this one - a glued pair the
# movement rules must never leave standing together.
func glued_neighbor() -> Bot_class:
	for other:Bot_class in G.GAME.BOTS_ARR:
		if other == self or not is_instance_valid(other):
			continue
		if other.state == STATE_DIE or other.state == STATE_RESPAWN or other.state == STATE_TRAPPED:
			continue
		var now:Vector2 = position - other.position
		if maxf(0.0, G.BOT_COLLISION_SIZE - absf(now.x)) * maxf(0.0, G.BOT_COLLISION_SIZE - absf(now.y)) > 0.0:
			return other
	return null

func escape_tile_open(cell:Vector2i) -> bool:
	if cell.x < 0 or cell.x >= G.Columns or cell.y < 0 or cell.y >= G.Rows:
		return false
	# A false brick (PIT) hides an empty cell - open like air.
	var tile:int = G.GAME.GRID[cell.y][cell.x]
	return tile != G.Tile.BRICKS and tile != G.Tile.SOLID

func escape_cell_open(cell:Vector2i) -> bool:
	return escape_tile_open(cell) and not bot_blocks_cell(cell)

func choose_escape_direction() -> int:
	var preferred:int = -1 if Body.scale.x > 0 else 1
	if is_instance_valid(G.Player) and G.Player.position.x != position.x:
		preferred = -1 if G.Player.position.x < position.x else 1
	# Prefer the player's side even if there is a hole below, and prefer a
	# cell that no body occupies: stepping into a walking bot freezes both.
	var open_side:int = 0
	for direction:int in [preferred, -preferred]:
		var side:Vector2i = Vector2i(xi + direction, yi - 1)
		if not escape_tile_open(side):
			continue
		if open_side == 0:
			open_side = direction
		if not bot_blocks_cell(side):
			return direction
	return open_side

func process_trap_escape(delta:float) -> void:
	match escape_phase:
		EscapePhase.WAIT:
			escape_timer += delta
			if escape_timer >= trapped_wait_seconds:
				escape_timer = 0.0
				escape_phase = EscapePhase.SHAKE
				ANIM.switch(_falling)
		EscapePhase.SHAKE:
			ANIM.process(delta)
			escape_timer += delta
			while escape_timer >= maxf(trapped_shake_step_seconds, 0.001) and shake_step < 10:
				escape_timer -= maxf(trapped_shake_step_seconds, 0.001)
				var magnitude:int = 1 if shake_step < 2 else 2
				x_offset = magnitude if shake_step % 2 == 0 else -magnitude
				shake_step += 1
			position.x = x + x_offset
			if shake_step == 10:
				x_offset = 0
				position.x = x
				escape_timer = 0.0
				escape_phase = EscapePhase.CLIMB
				ANIM.switch(_walk_ladder)
		EscapePhase.CLIMB:
			# Stay in the original hole until the whole exit has completed, so
			# regeneration can still kill a bot waiting beneath another bot.
			var hole_top:Vector2i = Vector2i(xi, yi - 1)
			if not escape_cell_open(hole_top):
				escape_wait_time += delta
				request_clear_trap_top(escape_wait_time >= escape_clear_seconds)
				ANIM.pause()
				return
			escape_wait_time = 0.0
			ANIM.resume()
			ANIM.process(delta)
			escape_timer += delta
			while escape_timer >= maxf(escape_pixel_seconds, 0.001) and y_offset > -G.Box_W:
				escape_timer -= maxf(escape_pixel_seconds, 0.001)
				y_offset -= 1
			position.y = y + y_offset
			# Release the temporary support as soon as the bot's center leaves
			# the hole, rather than keeping the hole occupied until step-out ends.
			if G.GAME.cell_from_position(position) != Vector2i(xi, yi) and G.GAME.GRID[yi][xi] == G.Tile.SOLID:
				G.GAME.GRID[yi][xi] = G.Tile.TRAP
			if y_offset <= -G.Box_W:
				escape_timer = 0.0
				escape_phase = EscapePhase.STEP_OUT
				ANIM.switch(_walk_floor)
		EscapePhase.STEP_OUT:
			if escape_direction == 0:
				escape_direction = choose_escape_direction()
			if escape_direction == 0:
				ANIM.pause()
				return
			var side_cell:Vector2i = Vector2i(xi + escape_direction, yi - 1)
			if not escape_cell_open(side_cell):
				# A body is walking through the exit cell. Ask it to move on
				# and, instead of waiting forever, simply take the other
				# side after a short grace.
				escape_wait_time += delta
				nudge_body_away(side_cell, escape_wait_time >= escape_clear_seconds)
				if escape_wait_time >= escape_rechoose_seconds:
					escape_wait_time = 0.0
					escape_direction = choose_escape_direction()
				ANIM.pause()
				return
			escape_wait_time = 0.0
			ANIM.resume()
			ANIM.process(delta)
			Body.scale.x = -escape_direction
			escape_timer += delta
			while escape_timer >= maxf(escape_pixel_seconds, 0.001) and absi(x_offset) < G.Box_W:
				escape_timer -= maxf(escape_pixel_seconds, 0.001)
				x_offset += escape_direction
			position.x = x + x_offset
			if absi(x_offset) >= G.Box_W:
				# The old hole may already have regenerated while we stepped out.
				if G.GAME.GRID[yi][xi] == G.Tile.SOLID:
					G.GAME.GRID[yi][xi] = G.Tile.TRAP
				xi += escape_direction
				yi -= 1
				x += escape_direction * G.Box_W
				y -= G.Box_W
				x_offset = 0
				y_offset = 0
				update_cell_info()
				var below:int = G.GAME.GRID[yi + 1][xi]
				if below < G.Tile.LADDER:
					enter_state(STATE_FALLING)
				else:
					enter_state(STATE_WALK_FLOOR)


# A bot standing on a trapped bot is legitimate support, but must move off
# that support before the trapped bot can climb. Reserve a real side cell;
# never let the two bodies pass through one another.
# Ask the body standing on `cell` to step aside; the trapped bot below it
# owns the hole and must be able to leave. `force` bypasses the reservation
# queue once the wait has lasted long enough - the same rule the stand
# watchdog uses, so a body that never moves can never seal a hole forever.
func nudge_body_away(cell:Vector2i, force:bool) -> bool:
	for other:Bot_class in G.GAME.BOTS_ARR:
		if not is_instance_valid(other) or other == self:
			continue
		if other.state != STATE_IDLE and other.state != STATE_WALK_FLOOR and other.state != STATE_FALLING:
			continue
		if other.xi != cell.x or other.yi != cell.y:
			continue
		if other.priority_target != Vector2i(-1, -1):
			continue
		# Only a centred body can be redirected; a body in the middle of its
		# step finishes it first and is asked again on the next frame.
		if other.x_offset != 0 or other.y_offset != 0:
			continue
		var preferred:int = -1 if is_instance_valid(G.Player) and G.Player.position.x < other.position.x else 1
		for direction:int in [preferred, -preferred]:
			var side:Vector2i = cell + Vector2i(direction, 0)
			if side.y < G.GAME.visible_top_row or side.y >= G.Rows or side.x < 0 or side.x >= G.Columns:
				continue
			if not G.GAME.bot_pathfinder.can_step(G.GAME, cell, side):
				continue
			if other.bot_blocks_cell(side):
				continue
			var tile:int = G.GAME.GRID[side.y][side.x]
			if tile == G.Tile.BRICKS or tile == G.Tile.SOLID:
				continue
			var granted:bool = G.GAME.steal_bot_step(other, side) if force else G.GAME.request_bot_step(other, side)
			if not granted:
				continue
			other.priority_target = side
			other.priority_faller = null
			other.ai_target_cell = side
			other.ai_direction = Vector2i(direction, 0)
			other.detour_cells.clear()
			other.waiting_on = null
			other.waiting_for_bot = false
			other.glue_time = 0.0
			other.frozen_wait_time = 0.0
			if other.state == STATE_FALLING:
				other.enter_state(STATE_WALK_FLOOR)
			other.ANIM.resume()
			return true
	return false

func request_clear_trap_top(force:bool = false) -> void:
	nudge_body_away(Vector2i(xi, yi - 1), force)

func blocking_bot(direction:Vector2) -> Bot_class:
	if direction == Vector2.ZERO:
		return null
	var next_position:Vector2 = position + direction
	for other:Bot_class in G.GAME.BOTS_ARR:
		if not is_instance_valid(other) or other == self:
			continue
		if other.state == STATE_DIE or other.state == STATE_RESPAWN:
			continue
		# Trapped bots are handled as floor by process_falling, not as an
		# airborne blocking character.
		if state == STATE_FALLING and other.state == STATE_TRAPPED and y_offset >= 0:
			if G.GAME.cell_from_position(other.position) == Vector2i(xi, yi + 1):
				continue
		var now:Vector2 = position - other.position
		var next:Vector2 = next_position - other.position
		var overlap_now:float = maxf(0.0, G.BOT_COLLISION_SIZE - absf(now.x)) * maxf(0.0, G.BOT_COLLISION_SIZE - absf(now.y))
		# A glued pair must separate: the lower-priority bot may not follow
		# the winner step for step, or the two stay overlapped forever.
		if overlap_now > 0.0 and state != STATE_FALLING and other.state != STATE_FALLING and chase_priority(other) > 0:
			var relative:Vector2 = next_position - (other.position + other.intended_motion())
			var overlap_relative:float = maxf(0.0, G.BOT_COLLISION_SIZE - absf(relative.x)) * maxf(0.0, G.BOT_COLLISION_SIZE - absf(relative.y))
			if overlap_relative >= overlap_now:
				return other
			continue
		var overlap_next:float = maxf(0.0, G.BOT_COLLISION_SIZE - absf(next.x)) * maxf(0.0, G.BOT_COLLISION_SIZE - absf(next.y))
		# Only permit an already-overlapping pair to move apart. Never begin
		# an overlap, including perpendicular movement at a ladder entrance.
		if overlap_next > 0.0 and (overlap_now == 0.0 or overlap_next >= overlap_now):
			return other
	return null

func try_slide_fall_corner(delta:float) -> bool:
	if state != STATE_FALLING or x_offset == 0:
		return false
	var step:int = -signi(x_offset) * mini(absi(x_offset), move_speed)
	if blocking_bot(Vector2(step, 0)) != null:
		return false
	ANIM.process(delta)
	if movement_delay > 0:
		movement_delay -= 1
	else:
		movement_delay = 1
		x_offset += step
		position.x = x + x_offset
	waiting_for_bot = false
	return true

func clear_priority_step() -> void:
	priority_target = Vector2i(-1, -1)
	priority_faller = null
	preserve_vertical_offset = false

func try_clear_falling_column(faller:Bot_class) -> bool:
	if not is_instance_valid(faller) or faller.state != STATE_FALLING:
		return false
	if state == STATE_FALLING or state == STATE_TRAPPED or state == STATE_DIE or state == STATE_RESPAWN:
		return false
	# A bot already travelling along a tube should keep moving through,
	# not be forced to stop or reverse for the falling bot.
	if state == STATE_WALK_TUBE and ai_direction.x != 0:
		return false
	if priority_target != Vector2i(-1, -1):
		return priority_faller == faller
	# A falling bot must actually be above this bot and in its column.
	if faller.position.y >= position.y or absf(faller.position.x - position.x) >= G.Box_W:
		return false
	var cell:Vector2i = Vector2i(xi, yi)
	var directions:Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT]
	# Prefer the side already faced when both sides are available.
	if Body.scale.x < 0:
		directions.reverse()
	for direction:Vector2i in directions:
		var target:Vector2i = cell + direction
		if not G.GAME.bot_pathfinder.can_step(G.GAME, cell, target):
			continue
		# Do not enter a real wall, another bot, or a reserved destination.
		var tile:int = G.GAME.GRID[target.y][target.x]
		if tile == G.Tile.BRICKS or tile == G.Tile.SOLID or bot_blocks_cell(target):
			continue
		if not G.GAME.request_bot_step(self, target):
			continue
		priority_target = target
		priority_faller = faller
		preserve_vertical_offset = true
		ai_target_cell = target
		ai_direction = direction
		detour_cells.clear()
		return true
	return false

func priority_step_complete() -> bool:
	return priority_target != Vector2i(-1, -1) and xi == priority_target.x and x_offset == 0

func wait_for_priority_faller() -> bool:
	if not priority_step_complete() or not is_instance_valid(priority_faller):
		return false
	if priority_faller.state != STATE_FALLING:
		return false
	# Stay aside until the falling body has passed our height or column.
	return priority_faller.position.y < position.y + G.Box_W and absf(priority_faller.position.x - position.x) < G.Box_W * 2

# Priority for the deadlock resolver: the bot closer to the hero goes
# first; equal distances keep the stable spawn order. Negative means
# `self` outranks `other`. Closeness follows the original PSEUDO_DISTANCE.
func chase_priority(other:Bot_class) -> int:
	var player:Vector2i = GuardAI.player_cell(G.GAME)
	var mine:int = 255
	var theirs:int = 255
	if player.x >= 0:
		mine = GuardAI.pseudo_distance(Vector2i(xi, yi), xi, yi, player)
		theirs = GuardAI.pseudo_distance(Vector2i(other.xi, other.yi), other.xi, other.yi, player)
	if mine != theirs:
		return -1 if mine < theirs else 1
	return -1 if G.GAME.BOTS_ARR.find(self) <= G.GAME.BOTS_ARR.find(other) else 1

# Deadlock yield: the lower-priority bot drops its reservations and looks
# for another way back onto the chase path - a side step away from the
# winner first, then the usual detour.
func yield_to(winner:Bot_class) -> void:
	clear_priority_step()
	G.GAME.clear_bot_step(self)
	queue_wait_time = 0.0
	detour_cells.clear()
	waiting_on = null
	waiting_for_bot = false
	if x_offset != 0 or y_offset != 0:
		return
	var cell:Vector2i = Vector2i(xi, yi)
	var away:int = 0
	if is_instance_valid(winner):
		away = signi(xi - winner.xi)
	var directions:Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT]
	if away > 0:
		directions = [Vector2i.RIGHT, Vector2i.LEFT]
	for direction:Vector2i in directions:
		var target:Vector2i = cell + direction
		if not G.GAME.bot_pathfinder.can_step(G.GAME, cell, target):
			continue
		# Do not enter a wall, another bot, or a reserved destination.
		var tile:int = G.GAME.GRID[target.y][target.x]
		if tile == G.Tile.BRICKS or tile == G.Tile.SOLID or bot_blocks_cell(target):
			continue
		if not G.GAME.request_bot_step(self, target):
			continue
		ai_target_cell = target
		ai_direction = direction
		return
	try_detour()

# Predict the displacement made by the existing movement step.
func intended_motion() -> Vector2:
	if state == STATE_FALLING:
		var align_x:int = 0
		if not preserve_horizontal_offset:
			align_x = -signi(x_offset) * mini(absi(x_offset), move_speed)
		return Vector2(align_x, fall_speed)
	# Base movement gives valid vertical movement priority over horizontal.
	if y_dir != 0:
		var above_or_below:int = yi + y_dir
		if above_or_below >= 0 and above_or_below < G.Rows:
			var next_tile:int = G.GAME.GRID[above_or_below][xi]
			if y_dir < 0 and (state == STATE_WALK_LADDER or current_cell == G.Tile.LADDER):
				return Vector2(-signi(x_offset) * mini(absi(x_offset), move_speed), -move_speed)
			if y_dir > 0 and (state == STATE_WALK_LADDER or current_cell == G.Tile.LADDER or next_tile == G.Tile.LADDER):
				return Vector2(-signi(x_offset) * mini(absi(x_offset), move_speed), move_speed)
	var align_y:int = 0
	if x_dir != 0 and not preserve_vertical_offset:
		align_y = -signi(y_offset) * mini(absi(y_offset), move_speed)
	return Vector2(x_dir * move_speed, align_y)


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
	# World mode: guards wait until the hero comes close. Classic stages
	# keep the original global chase.
	if is_instance_valid(G.GAME):
		asleep = G.GAME.world_mode

## The freeze gun caught this guard: the frame he was on is kept and he
## turns into a ghost that blinks out of existence for a few seconds.
func freeze_for(seconds:float) -> void:
	ice_seconds = maxf(ice_seconds, seconds)
	if ANIM.anim_speed > 0:
		ANIM.pause()
	ice_phase = 0.0
	ice_index = 0
	_set_ice_alpha(ICE_ALPHAS[0])

func _set_ice_alpha(value:float) -> void:
	if Body != null:
		Body.modulate = Color(ICE_COLOUR.r, ICE_COLOUR.g, ICE_COLOUR.b, value)

## The blink itself: a slow four-step cycle, the same rhythm a ghost would use.
func update_ice(delta:float) -> void:
	ice_phase += delta
	if ice_phase >= ICE_BLINK_SECONDS:
		ice_phase = 0.0
		ice_index = (ice_index + 1) % ICE_ALPHAS.size()
		_set_ice_alpha(ICE_ALPHAS[ice_index])

func thaw() -> void:
	if ice_seconds <= 0.0:
		return
	reset_ice()

## Back to solid, whatever the blink was doing. Death, a trap and a respawn
## all go through this: a guard never comes back as an invisible ghost.
func reset_ice() -> void:
	ice_seconds = 0.0
	ice_phase = 0.0
	ice_index = 0
	if Body != null:
		Body.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if ANIM != null and ANIM.anim_speed == 0:
		ANIM.resume()

# Any state that takes the guard off the board ends the ghost with it.
func enter_state(new_state: int) -> void:
	if new_state == STATE_DIE or new_state == STATE_RESPAWN or new_state == STATE_TRAPPED:
		reset_ice()
	super.enter_state(new_state)

func _process(delta: float) -> void:
	if not G.GAME.gameplay_active:
		return
	# Frozen: nothing moves, not even the pose. Only the alpha blinks, and
	# when the time is up the guard is solid again - the timer runs out here,
	# so the reset is called here too (thaw() would have nothing left to do).
	if ice_seconds > 0.0:
		ice_seconds -= delta
		if ice_seconds <= 0.0:
			ice_seconds = 0.0
			reset_ice()
		else:
			update_ice(delta)
			return
	if asleep and not world_wake():
		return
	process_bot(delta)
	# Must run even when process_bot waits/returns early: that is exactly
	# how a bot could hover on another bot's head forever.
	ensure_supported(delta)
	update_gold_blink(delta)

# World mode only: the guard stands still until the hero comes within the
# wake distance (and never wakes during the entry grace). Classic stages
# set asleep = false on spawn, so this returns true at once there.
func world_wake() -> bool:
	if not G.GAME.world_mode:
		asleep = false
		return true
	if G.GAME.entry_grace > 0.0 or not is_instance_valid(G.Player):
		return false
	var distance_cells:float = G.Player.position.distance_to(position) / float(G.Box_W)
	if distance_cells <= WAKE_DISTANCE_CELLS:
		asleep = false
		return true
	return false

func update_gold_blink(delta:float) -> void:
	if gold_pocket == 0:
		gold_blink_timer = 0.0
		gold_blink_visible = false
	else:
		var interval:float = maxf(gold_blink_interval, 0.001)
		gold_blink_timer += delta
		while gold_blink_timer >= interval:
			gold_blink_timer -= interval
			gold_blink_visible = not gold_blink_visible
	ANIM.set_visual_suffix("_gold" if gold_blink_visible else "")

func update_ai_direction() -> void:
	if state == STATE_FALLING:
		clear_priority_step()
		G.GAME.clear_bot_step(self)
		detour_cells.clear()
		step_from = Vector2i(-1, -1)
		step_from_2 = Vector2i(-1, -1)
		flip_guard = Vector2i(-1, -1)
		return
	if priority_target != Vector2i(-1, -1):
		if not priority_step_complete():
			# A reversed or re-routed side step must not park the bot
			# forever: once it stands centred and no longer heads for the
			# priority target, the stale priority is dropped and the
			# normal decision runs again.
			if x_offset != 0 or y_offset != 0 or ai_target_cell == priority_target:
				return
			clear_priority_step()
			G.GAME.clear_bot_step(self)
		elif wait_for_priority_faller():
			return
		else:
			clear_priority_step()
			G.GAME.clear_bot_step(self)
			ai_target_cell = Vector2i(-1, -1)
			ai_direction = Vector2i.ZERO
	if x_offset != 0 or y_offset != 0:
		# Finish the current cell step first. The original re-decides every
		# tick; at cell granularity the decision is taken at the cell center.
		return
	var current:Vector2i = Vector2i(xi, yi)
	if ai_target_cell != Vector2i(-1, -1) and ai_target_cell != current:
		if G.GAME.bot_pathfinder.can_step(G.GAME, current, ai_target_cell):
			return
	G.GAME.clear_bot_step(self)
	ai_target_cell = Vector2i(-1, -1)
	ai_direction = Vector2i.ZERO
	# The original engine heuristic (docs/GUARD_AI.md): same-row chase or the
	# best local candidate. With no candidate the guard stands still - that
	# is how a bot stays caught in a brick pocket, so there is no pacing
	# fallback here.
	if GuardAI.player_cell(G.GAME) != flip_guard:
		flip_guard = Vector2i(-1, -1)
	var ranked:Array[Vector2i] = GuardAI.rank_actions(G.GAME, self)
	if ranked.is_empty():
		return
	var direction:Vector2i = ranked[0]
	var target:Vector2i = current + direction
	# Terrain blocks mean "stop here" in the original (the tower blockade);
	# only a bot in the way is worth an alternative (see try_detour).
	if target.y < G.GAME.visible_top_row or target.y >= G.Rows or target.x < 0 or target.x >= G.Columns:
		return
	var tile:int = G.GAME.GRID[target.y][target.x]
	if tile == G.Tile.BRICKS or tile == G.Tile.SOLID:
		return
	# Break the two-cell ladder dance: only a real ping-pong is refused -
	# the bot has just walked A -> B -> A and wants B again, so it takes
	# the next action and walks off instead of oscillating. A plain turn
	# back after a longer path is legitimate and stays allowed, or the
	# bot marches away from a standing player forever. A dead end still
	# gets its return step (no alternative means the return is the only way).
	if flip_guard != Vector2i(-1, -1) and target == step_from and step_from_2 == current:
		var picked:Vector2i = Vector2i.ZERO
		for candidate:Vector2i in ranked.slice(1):
			var alt:Vector2i = current + candidate
			if alt == step_from:
				continue
			if alt.y < G.GAME.visible_top_row or alt.y >= G.Rows or alt.x < 0 or alt.x >= G.Columns:
				continue
			var alt_tile:int = G.GAME.GRID[alt.y][alt.x]
			if alt_tile == G.Tile.BRICKS or alt_tile == G.Tile.SOLID:
				continue
			picked = candidate
			break
		if picked == Vector2i.ZERO:
			picked = direction
		direction = picked
		target = current + direction
	ai_target_cell = target
	ai_direction = direction
	if step_from != current:
		step_from_2 = step_from
		step_from = current
	flip_guard = GuardAI.player_cell(G.GAME)

# A head-on can freeze two bots between cell centers: no request runs
# mid-step, so the queue machinery never gets a chance to break the tie.
# The bot further from the player slides back to its own center and yields
# from there; the winner then completes its step.
# A parked body (centre-aligned, no step planned, standing still) blocks a
# narrow passage exactly like a wall. Standing at a wall stays authentic, so
# the parked bot is left alone - but the bot waiting BEHIND it must not wait
# forever: after a longer grace the waiter gives up its own step and picks a
# new route. This closes the "two bots frozen after climbing out of the pits"
# shape, where neither side owns a reservation any more.
# Standing at a wall is authentic and must survive this rule: the step the
# ranking wants is checked against the terrain and the bot pathfinder first.
# Only a wanted AND legal step that the bot keeps not taking is forced, and
# it still has to win the ordinary reservation, so two guards can never be
# pushed into the same cell.
func watchdog_release(delta:float) -> bool:
	if state == STATE_FALLING or state == STATE_TRAPPED or state == STATE_DIE or state == STATE_RESPAWN:
		stuck_time = 0.0
		stuck_cell = Vector2i(-1, -1)
		return false
	if x_offset != 0 or y_offset != 0:
		stuck_time = 0.0
		stuck_cell = Vector2i(-1, -1)
		return false
	var cell:Vector2i = Vector2i(xi, yi)
	if cell != stuck_cell:
		stuck_cell = cell
		stuck_time = 0.0
		return false
	stuck_time += delta
	if stuck_time < stuck_stand_seconds:
		return false
	var direction:Vector2i = GuardAI.decide(G.GAME, self)
	if direction == Vector2i.ZERO:
		stuck_time = 0.0
		return false
	var target:Vector2i = cell + direction
	if not step_is_open(cell, target):
		stuck_time = 0.0
		return false
	var desperate:bool = stuck_time >= desperate_stand_seconds
	if desperate:
		# Nothing on the ranking worked for two and a half seconds - the
		# reservations are the only thing left to blame. Take the first
		# ranked action that is free of bodies and step through the queue.
		target = cell + direction
		var picked:Vector2i = Vector2i.ZERO
		for candidate:Vector2i in ranked_steps(cell, direction):
			var free_cell:Vector2i = cell + candidate
			if not step_is_open(cell, free_cell):
				continue
			if not step_is_body_free(free_cell):
				continue
			picked = candidate
			target = free_cell
			break
		if picked == Vector2i.ZERO:
			return false
	# Every wait is suspect now: drop them all and take the step.
	stuck_time = 0.0
	clear_priority_step()
	frozen_wait_time = 0.0
	frozen_wait_pos = Vector2(-1, -1)
	queue_wait_time = 0.0
	glue_time = 0.0
	unsupported_time = 0.0
	waiting_for_bot = false
	waiting_on = null
	detour_cells.clear()
	G.GAME.clear_bot_step(self)
	ai_target_cell = Vector2i(-1, -1)
	ai_direction = Vector2i.ZERO
	var granted:bool = G.GAME.steal_bot_step(self, target) if desperate else G.GAME.request_bot_step(self, target)
	if not granted:
		return false
	ai_target_cell = target
	ai_direction = target - cell
	x_dir = ai_direction.x
	y_dir = ai_direction.y
	ANIM.resume()
	return true

# Terrain leaves only one answer here: a ranked step into a wall, a brick or
# stone, or off the playfield, is the authentic stand and stays allowed.
func step_is_open(cell:Vector2i, target:Vector2i) -> bool:
	if target.y < G.GAME.visible_top_row or target.y >= G.Rows or target.x < 0 or target.x >= G.Columns:
		return false
	var tile:int = G.GAME.GRID[target.y][target.x]
	if tile == G.Tile.BRICKS or tile == G.Tile.SOLID:
		return false
	return G.GAME.bot_pathfinder.can_step(G.GAME, cell, target)

func step_is_body_free(target:Vector2i) -> bool:
	var center:Vector2 = G.GAME.get_position_from_GRID_indexes(target)
	for other:Bot_class in G.GAME.BOTS_ARR:
		if other == self or not is_instance_valid(other) or other.state == STATE_DIE or other.state == STATE_RESPAWN:
			continue
		if absf(other.position.x - center.x) < G.BOT_COLLISION_SIZE and absf(other.position.y - center.y) < G.BOT_COLLISION_SIZE:
			return false
	return true

# Ranked actions first, then the plain neighbour steps closest to the player.
func ranked_steps(cell:Vector2i, preferred:Vector2i) -> Array[Vector2i]:
	var steps:Array[Vector2i] = GuardAI.rank_actions(G.GAME, self)
	steps.append(preferred)
	var player:Vector2i = GuardAI.player_cell(G.GAME)
	var fallbacks:Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if player.x >= 0:
		fallbacks.sort_custom(func(a:Vector2i, b:Vector2i) -> bool:
			var da:int = absi(cell.x + a.x - player.x) + absi(cell.y + a.y - player.y)
			var db:int = absi(cell.x + b.x - player.x) + absi(cell.y + b.y - player.y)
			return da < db)
	for fallback:Vector2i in fallbacks:
		if not steps.has(fallback):
			steps.append(fallback)
	return steps

func try_release_from_frozen(blocker:Character_class, delta:float) -> bool:
	if not (blocker is Bot_class):
		frozen_wait_time = 0.0
		frozen_wait_pos = Vector2(-1, -1)
		return false
	var parked:Bot_class = blocker as Bot_class
	if parked.x_offset != 0 or parked.y_offset != 0 or parked.ai_direction != Vector2i.ZERO:
		frozen_wait_time = 0.0
		frozen_wait_pos = Vector2(-1, -1)
		return false
	if parked.position != frozen_wait_pos or parked.state == STATE_FALLING:
		frozen_wait_pos = parked.position
		frozen_wait_time = 0.0
		return false
	frozen_wait_time += delta
	if frozen_wait_time < detour_wait_seconds * 2.0:
		return false
	frozen_wait_time = 0.0
	frozen_wait_pos = Vector2(-1, -1)
	G.GAME.clear_bot_step(self)
	# Take the next ranked step that is free right now; the parked cell is
	# a wall, so it is skipped automatically. Only when nothing is free is
	# the whole step dropped.
	if x_offset == 0 and y_offset == 0:
		try_detour()
		if ai_target_cell != Vector2i(-1, -1):
			return true
	reverse_step()
	return true

func reverse_step() -> void:
	# The whole step is given up - the side-step priority must go with it.
	# A leftover priority_target would park update_ai_direction in its
	# early return forever (the step it waits for is no longer moving).
	clear_priority_step()
	frozen_wait_time = 0.0
	frozen_wait_pos = Vector2(-1, -1)
	ai_target_cell = Vector2i(-1, -1)
	ai_direction = Vector2i.ZERO
	G.GAME.clear_bot_step(self)
	detour_cells.clear()
	queue_wait_time = 0.0
	waiting_for_bot = false
	waiting_on = null
	step_from = Vector2i(-1, -1)
	step_from_2 = Vector2i(-1, -1)
	flip_guard = Vector2i(-1, -1)
	# Slide the whole way back to the centre over the next few frames (a
	# couple of pixels a frame) instead of one nudge per wait cycle.
	retracting = x_offset != 0 or y_offset != 0

# Move the body back to its own cell centre, one movement step per frame.
func process_retract() -> void:
	ANIM.pause()
	var done:bool = true
	if x_offset != 0:
		if absi(x_offset) <= move_speed:
			x_offset = 0
		else:
			x_offset -= signi(x_offset) * move_speed
			done = false
	if y_offset != 0:
		if absi(y_offset) <= move_speed:
			y_offset = 0
		else:
			y_offset -= signi(y_offset) * move_speed
			done = false
	position.x = x + x_offset
	position.y = y + y_offset
	if done:
		retracting = false

# The original has no detours: a blocked step is a stand-still until the way
# clears. Our reservation queue can deadlock instead, so after the wait the
# next ranked candidates are tried while another bot holds the way; with
# nothing free the guard simply stands (the authentic trap behaviour).
func try_detour() -> void:
	if x_offset != 0 or y_offset != 0:
		return
	queue_wait_time = 0.0
	var current:Vector2i = Vector2i(xi, yi)
	var candidates:Array[Vector2i] = GuardAI.rank_actions(G.GAME, self)
	# Plain neighbour steps are last-resort fallbacks: when a head-on
	# blocks the only ranked action, any legal step aside breaks the
	# meeting - the next decision re-targets the player anyway. They are
	# tried closest to the player first so an escape step never looks
	# like running away.
	var player:Vector2i = GuardAI.player_cell(G.GAME)
	var fallbacks:Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if player.x >= 0:
		fallbacks.sort_custom(func(a:Vector2i, b:Vector2i) -> bool:
			var da:int = absi(current.x + a.x - player.x) + absi(current.y + a.y - player.y)
			var db:int = absi(current.x + b.x - player.x) + absi(current.y + b.y - player.y)
			return da < db)
	for direction:Vector2i in fallbacks:
		if not candidates.has(direction):
			candidates.append(direction)
	for direction:Vector2i in candidates:
		var target:Vector2i = current + direction
		if target.y < G.GAME.visible_top_row or target.y >= G.Rows or target.x < 0 or target.x >= G.Columns:
			continue
		var tile:int = G.GAME.GRID[target.y][target.x]
		if tile == G.Tile.BRICKS or tile == G.Tile.SOLID or bot_blocks_cell(target):
			continue
		if not G.GAME.bot_pathfinder.can_step(G.GAME, current, target):
			continue
		if not G.GAME.request_bot_step(self, target):
			continue
		ai_target_cell = target
		ai_direction = direction
		return
	G.GAME.clear_bot_step(self)
	detour_cells.clear()
	ai_target_cell = Vector2i(-1, -1)
	ai_direction = Vector2i.ZERO

# GUARD_DROP_GOLD: the carry countdown ticks per cell transition; the box is
# placed into the leaving cell when it expires and the cell is empty.
# One legality test for every gold drop: the cell must be empty path (never
# a ladder, tube or false brick cell), hold no box yet and stand on real
# support - brick, concrete, a ladder or the winning ladder. A box can
# therefore never appear inside a ladder or in mid-air.
func gold_can_drop(cell:Vector2i) -> bool:
	if cell.x < 0 or cell.x >= G.Columns or cell.y < 0 or cell.y >= G.Rows:
		return false
	if G.GAME.PATH_GRID[cell.y][cell.x] != G.EMPTY_CELL:
		return false
	if G.GAME.GOLD_GRID[cell.y][cell.x] == G.Tile.GOLD:
		return false
	if cell.y + 1 >= G.Rows:
		return false
	var below:int = G.GAME.GRID[cell.y + 1][cell.x]
	return below == G.Tile.BRICKS or below == G.Tile.SOLID or below == G.Tile.LADDER or below == G.Tile.WIN_LADDER

func gold_drop(cell:Vector2i) -> bool:
	if not gold_can_drop(cell):
		return false
	gold_pocket = 0
	G.GAME.GOLD_create(cell, gold_home_cell)
	gold_home_cell = Vector2i(-1, -1)
	return true

# Drop a carried box on the cell just left behind. The carry countdown only
# ticks on real steps, so a bot that falls never unloads in mid-air; when no
# cell is legal the box stays in the pocket for the next step (and leaves
# the room with the bot if it never finds one).
func try_drop_gold(cell:Vector2i) -> void:
	gold_carry_steps -= 1
	if gold_carry_steps > 0:
		return
	if not gold_drop(cell):
		gold_carry_steps = 1

func ensure_supported(delta:float) -> void:
	if state != STATE_IDLE and state != STATE_WALK_FLOOR and state != STATE_WALK_LADDER and state != STATE_WALK_TUBE:
		unsupported_time = 0.0
		return
	# Inside a dug row, on a ladder or tube, the tile itself is the support.
	# A false brick (PIT) hides empty air and is never a floor of its own:
	# a body inside it falls through unless real support sits below (solid
	# ground, a ladder - the climb-down case - or a bot's head).
	if current_cell != G.EMPTY_CELL and current_cell != G.Tile.PIT:
		unsupported_time = 0.0
		return
	# A ladder below is real support too (walking across a ladder top must
	# never be treated as hovering - that bounced bots forever). So is a
	# live bot's head below: standing on a head is legal support.
	if is_solid_cell(xi, yi + 1) or (yi + 1 < G.Rows and G.GAME.GRID[yi + 1][xi] >= G.Tile.LADDER) or G.GAME.trapped_bot_at(Vector2i(xi, yi + 1)) or G.GAME.bot_head_at(Vector2i(xi, yi + 1), self) != null:
		unsupported_time = 0.0
		return
	unsupported_time += delta
	# Aligned bots fall at once; a bot mid-transition may finish its step first.
	if (x_offset == 0 and y_offset == 0) or unsupported_time >= 0.35:
		unsupported_time = 0.0
		waiting_for_bot = false
		G.GAME.clear_bot_step(self)
		detour_cells.clear()
		ai_target_cell = Vector2i(-1, -1)
		ai_direction = Vector2i.ZERO
		enter_state(STATE_FALLING)

func process_respawn(delta:float) -> void:
	# The guard comes back visible, always.
	if ice_seconds > 0.0 or Body != null and Body.modulate.a < 1.0:
		reset_ice()
	respawn_timer += delta
	var interval:float = maxf(respawn_frame_seconds, 0.001)
	while respawn_timer >= interval:
		respawn_timer -= interval
		if respawn_forward:
			if respawn_frame_index >= 3:
				# At the end of a pulse the cell must be free to appear.
				if not bot_blocks_cell(Vector2i(xi, yi)):
					enter_state(STATE_FALLING)
					return
				respawn_forward = false
				respawn_frame_index = 2
			else:
				respawn_frame_index += 1
		else:
			if respawn_frame_index <= 0:
				respawn_forward = true
				respawn_frame_index = 1
			else:
				respawn_frame_index -= 1
		ANIM.frame = respawn_frame_index

func process_bot(delta: float) -> void:
	# The center, not the stored escape-cell coordinates, determines whether
	# the bot is inside a restored brick. Check throughout its entire cycle.
	if state != STATE_DIE and state != STATE_RESPAWN:
		var center_cell:Vector2i = G.GAME.cell_from_position(position)
		var embedded:bool = false
		var drop_cell:Vector2i = center_cell
		if center_cell.x >= 0 and center_cell.x < G.Columns and center_cell.y >= 0 and center_cell.y < G.Rows:
			embedded = G.GAME.GRID[center_cell.y][center_cell.x] == G.Tile.BRICKS
		# The logical cell too: on a frame boundary the center can read as
		# the neighbouring cell while the body is committed to this one.
		# Skip it during a trap escape - there xi/yi are stale by design.
		if not embedded and state != STATE_TRAPPED and xi >= 0 and xi < G.Columns and yi >= 0 and yi < G.Rows:
			if G.GAME.GRID[yi][xi] == G.Tile.BRICKS:
				embedded = true
				drop_cell = Vector2i(xi, yi)
		if embedded:
			waiting_for_bot = false
			is_empty_cell = false
			if gold_pocket == 1:
				var corpse_cell:Vector2i = Vector2i(drop_cell.x, maxi(drop_cell.y - 1, 0))
				# Same legality rule as any other drop: an empty cell with
				# real support. When none of the cells above the corpse takes
				# the box, the bot keeps carrying it: it respawns with the box
				# in the pocket and drops it at the first legal step, so a
				# pile never vanishes from the room.
				var corpse_dropped:bool = false
				for _drop_try:int in range(3):
					if gold_drop(corpse_cell):
						corpse_dropped = true
						break
					corpse_cell.y = maxi(corpse_cell.y - 1, 0)
				if not corpse_dropped:
					gold_carry_steps = 1
			enter_state(STATE_DIE)
	# Считываем направления из глобальных флагов (установленных Controls_HUD)
	if state == STATE_DIE:
		retracting = false
		clear_priority_step()
		G.GAME.clear_bot_step(self)
		detour_cells.clear()
		queue_wait_time = 0.0
		waiting_on = null
		ai_target_cell = Vector2i(-1, -1)
		ai_direction = Vector2i.ZERO
		#prints("state == STATE_DIE ~ ", ANIM.anim_speed)
		ANIM.process(delta)
		if ANIM.anim_speed == 0:
			# respawn at random position~
			if is_empty_cell == false:
				var free_columns:Array[int] = []
				for column in range(1, G.Columns - 1):
					if G.GAME.GRID[G.GAME.visible_top_row][column] == G.EMPTY_CELL and not bot_blocks_cell(Vector2i(column, G.GAME.visible_top_row)):
						free_columns.append(column)
				if not free_columns.is_empty():
					var random_xi:int = free_columns[randi_range(0, free_columns.size() - 1)]
					var respawn_index:Vector2i = Vector2i(random_xi, G.GAME.visible_top_row)
					is_empty_cell = true
					var new_position_vec:Vector2i = G.GAME.get_position_from_GRID_indexes(respawn_index)
					setup(new_position_vec.x, new_position_vec.y, respawn_index.x, respawn_index.y)
					respawn_timer = 0.0
					respawn_frame_index = 0
					respawn_forward = true
					enter_state(STATE_RESPAWN)
		return
	else:
		if state == STATE_TRAPPED:
			process_trap_escape(delta)
			return
		else:
			if state == STATE_RESPAWN:
				process_respawn(delta)
				return
	
	# A reversal owns the bot until it is back on its centre.
	if retracting:
		process_retract()
		return

	# Movement is grid-aligned but xi/yi change at the cell boundary. Wait
	# until the visual center is reached before collecting a gold piece.
	if x_offset == 0 and y_offset == 0 and gold_pocket == 0:
		G.GAME.GOLD_get(self, Vector2i(xi, yi))
	# GUARD_DROP_GOLD ticks on step transitions only - never on free-fall
	# rows (the original calls it from the walk cases alone), so a box
	# cannot drop into mid-air while the bot falls off a ledge.
	if gold_pocket == 1:
		if gold_last_cell != Vector2i(xi, yi):
			var left_cell:Vector2i = gold_last_cell
			gold_last_cell = Vector2i(xi, yi)
			if left_cell.x >= 0 and state != STATE_FALLING:
				try_drop_gold(left_cell)
	else:
		gold_last_cell = Vector2i(xi, yi)

	# Watchdog runs before every wait branch below: whatever parked the bot
	# (a reservation chain, a stale priority, a body that will never move),
	# a long stand with a legal step available is broken here.
	if watchdog_release(delta):
		return

	# Glued pair safety net: two overlapping standing bodies must separate
	# at once instead of waiting for a decision cycle. The loser steps
	# aside; the winner keeps its route.
	if state != STATE_FALLING and state != STATE_TRAPPED and x_offset == 0 and y_offset == 0:
		var glued:Bot_class = glued_neighbor()
		if glued != null:
			glue_time += delta
			if glue_time >= 0.25:
				glue_time = 0.0
				if chase_priority(glued) > 0:
					yield_to(glued)
		else:
			glue_time = 0.0
	else:
		glue_time = 0.0

	if state != STATE_FALLING and priority_step_complete():
		if wait_for_priority_faller():
			if not waiting_for_bot:
				ANIM.pause()
			waiting_for_bot = true
			waiting_on = priority_faller
			return
		# Complete the original cell alignment after the column is clear.
		if y_offset != 0:
			var align_step:int = -signi(y_offset) * mini(absi(y_offset), move_speed)
			var align_blocker:Bot_class = blocking_bot(Vector2(0, align_step))
			if align_blocker == null:
				waiting_on = null
				if movement_delay > 0:
					movement_delay -= 1
				else:
					movement_delay = 1
				y_offset += align_step
				position.y = y + y_offset
			else:
				waiting_on = align_blocker
			ANIM.pause()
			return
	update_ai_direction()
	if wait_for_priority_faller():
		if not waiting_for_bot:
			ANIM.pause()
		waiting_for_bot = true
		waiting_on = priority_faller
		return
	x_dir = ai_direction.x
	y_dir = ai_direction.y
	
	if x_dir != 0:
		face_dir = -x_dir
		Body.scale.x = face_dir
	
	# Reserve the destination at the cell center, before entering a narrow
	# passage. FIFO keeps competing requests stable instead of swapping.
	if state != STATE_FALLING and x_offset == 0 and y_offset == 0 and ai_target_cell != Vector2i(-1, -1):
		if not G.GAME.request_bot_step(self, ai_target_cell):
			queue_wait_time += delta
			if queue_wait_time >= detour_wait_seconds:
				try_detour()
				queue_wait_time = 0.0
			elif try_release_from_frozen(waiting_on, delta):
				return
			if not waiting_for_bot:
				ANIM.pause()
			waiting_for_bot = true
			return
		queue_wait_time = 0.0

	# If diagonal centering is the only blocked component, descend vertically
	# first, then resume centering once there is room. No overlap is permitted.
	preserve_horizontal_offset = false
	if state == STATE_FALLING and x_offset != 0:
		if blocking_bot(intended_motion()) != null and blocking_bot(Vector2(0, fall_speed)) == null:
			preserve_horizontal_offset = true
	var blocker:Bot_class = blocking_bot(intended_motion())
	if blocker != null:
		if state == STATE_FALLING:
			# A diagonal fall can touch a bot's corner even though the
			# centering part alone moves away from it: slide first.
			if try_slide_fall_corner(delta):
				return
			# A falling body never hard-stops on another bot: either one
			# may be moving and neither can yield. Nudge the other aside,
			# then fall through; terrain still catches the landing.
			blocker.try_clear_falling_column(self)
		else:
			if blocker.state == STATE_FALLING:
				try_clear_falling_column(blocker)
			if not waiting_for_bot:
				ANIM.pause()
			waiting_for_bot = true
			waiting_on = blocker
			# Mutual mid-step block (head-on): break the tie after the
			# wait. Equal priorities fall back to a stable id order so
			# exactly one side slides back.
			queue_wait_time += delta
			if queue_wait_time >= detour_wait_seconds:
				queue_wait_time = 0.0
				var priority:int = chase_priority(blocker)
				if priority > 0 or (priority == 0 and get_instance_id() > blocker.get_instance_id()):
					reverse_step()
			# A winner may also lose time against a parked body: the
			# longer grace releases it, once, from the same blocker.
			try_release_from_frozen(blocker, delta)
			return
	if waiting_for_bot:
		waiting_for_bot = false
		ANIM.resume()
	waiting_on = null
	move(delta)
