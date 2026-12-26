## Base class for all characters
class_name Character_class
extends Node2D

var undefined:int = -1

var playable:bool = false

# ------------------------------------------------
# Экспортируемые параметры
# ------------------------------------------------
@export var Body: AnimatedSprite2D
@export var move_speed: int = 2		  # пикселей за шаг
@export var step_delay: float = 0.02	 # секунд между шагами
@export var stop_delay: float = 0.15	 # задержка перед IDLE

var movement_delay:int = 2
var walk_to_idle_delay_MAX:int = 30
var walk_to_idle_delay:int = 0 # walk_to_idle_delay_MAX
var tube_jump_delay_MAX:int = 6
var tube_jump_delay:int = 0

var fall_speed:int = 2

# ------------------------------------------------
# Константы состояний
# ------------------------------------------------
enum States { NONE, IDLE, WALK_FLOOR, WALK_LADDER, WALK_TUBE, FALLING, SHOOT, DIE, WINNER, TRAPPED, RESPAWN }
const STATE_IDLE = 1
const STATE_WALK_FLOOR= 2
const STATE_WALK_LADDER= 3
const STATE_WALK_TUBE = 4
const STATE_FALLING = 5
const STATE_SHOOT = 6
const STATE_DIE = 7
const STATE_WINNER = 8
const STATE_TRAPPED = 9
const STATE_RESPAWN = 10

# animation names~
var _idle:StringName = &"idle"
var _walk_floor:StringName = &"walk_floor"
var _walk_ladder:StringName = &"walk_ladder"
var _walk_tube:StringName = &"walk_tube"
var _falling:StringName = &"falling"
var _shoot:StringName = &"shoot"
var _die:StringName = &"die"
var _winner:StringName = &"winner"
var _trapped:StringName = &"trapped"
var _respawn:StringName = &"respawn"

# ------------------------------------------------
# Переменные состояния
# ------------------------------------------------
var state: int = STATE_IDLE
# Whether the current poses are the gun set (see use_gun_frames).
var gun_frames: bool = false
var current_cell: int = G.EMPTY_CELL
var current_cell_value: String = ""

var x: int = 0
var y: int = 0
var x_offset: int = 0
var y_offset: int = 0
var xi: int = -1
var yi: int = -1

var x_dir: int = 0
var y_dir: int = 0
var face_dir: int = 1
var at_center: bool = true
# Used only when a bot steps sideways to clear a falling bot's column.
var preserve_vertical_offset:bool = false
# Falling bots can defer horizontal centering while another bot passes.
var preserve_horizontal_offset:bool = false

var step_timer: float = 0.0
var stop_timer: float = 0.0

var ANIM: Animation_class

# ------------------------------------------------
# Конструктор и инициализация
# ------------------------------------------------
func _init() -> void:
	ANIM = Animation_class.new()

func setup(start_x: int, start_y: int, start_xi: int, start_yi: int) -> void:
	x = start_x
	y = start_y
	xi = start_xi
	yi = start_yi
	x_offset = 0
	y_offset = 0
	position.x = x
	position.y = y
	face_dir = -1
	Body.scale.x = 1
	update_cell_info()
	enter_state(STATE_IDLE)
	stop_timer = 0.0

# ------------------------------------------------
# Вспомогательные функции
# ------------------------------------------------
func update_cell_info() -> void:
	current_cell = G.GAME.GRID[yi][xi]
	current_cell_value = G.cell_value_to_String(current_cell)
	# The player keeps the existing pickup behavior. Bots collect separately
	# when they reach the center, not when they cross a cell boundary.
	if playable:
		G.GAME.GOLD_get(self, Vector2i(xi, yi))

## A gun in the hands swaps every pose for its *_gun twin. The disintegrator
## has no twin (it is the start kit), so it keeps the plain set.
func use_gun_frames(on: bool) -> void:
	if gun_frames == on:
		return
	gun_frames = on
	var suffix: String = "_gun" if on else ""
	_idle = StringName("idle" + suffix)
	_walk_floor = StringName("walk_floor" + suffix)
	_walk_ladder = StringName("walk_ladder" + suffix)
	_walk_tube = StringName("walk_tube" + suffix)
	_falling = StringName("falling" + suffix)
	_shoot = StringName("shoot" + suffix)
	# die / winner / trapped / respawn have no gun twin: those poses stay.
	enter_state(state)

func is_solid_cell(cell_xi: int, cell_yi: int) -> bool:
	if cell_xi < 0 or cell_xi >= G.Columns or cell_yi < 0 or cell_yi >= G.Rows:
		return true
	if cell_yi < G.GAME.visible_top_row:
		# Only the hero may enter the hidden row, and only through the
		# revealed exit. Once there, side movement is allowed for testing.
		var through_exit:bool = playable and G.GAME.exit_ready and (G.GAME.exit_columns.has(cell_xi) or yi < G.GAME.visible_top_row)
		if not through_exit:
			return true
	var cell_val = G.GAME.GRID[cell_yi][cell_xi]
	return cell_val > G.Tile.LADDER and cell_val < G.Tile.HERO   # BRICKS (4), SOLID (5) — твёрдые

# ------------------------------------------------
# Управление состояниями и анимациями
# ------------------------------------------------
func enter_state(new_state: int) -> void:
	# Sound follows the feet: a whoosh the moment the hero leaves the
	# floor, cut the moment he lands - with a planted step A on the floor.
	if playable and ANIM.Body_link != null:
		if new_state == STATE_FALLING and state != STATE_FALLING:
			# The whoosh is forced: the shot that just dug the hole is
			# still ringing (0.67s) when the feet leave the floor, and its
			# higher priority used to swallow the fall - a silent drop.
			G.GAME.music.play_sfx("falling_down", 1, true)
		elif state == STATE_FALLING and new_state != STATE_FALLING:
			G.GAME.music.stop_sfx("falling_down")
			if new_state == STATE_IDLE or new_state == STATE_WALK_FLOOR:
				G.GAME.music.play_sfx("step_A")
	state = new_state
	if ANIM.Body_link != null:
		match state:
			STATE_IDLE:
				ANIM.switch(_idle)
			STATE_WALK_FLOOR:
				ANIM.switch(_walk_floor)
			STATE_WALK_LADDER:
				ANIM.switch(_walk_ladder)
			STATE_WALK_TUBE:
				ANIM.switch(_walk_tube)
				tube_jump_delay = tube_jump_delay_MAX
			STATE_FALLING:
				ANIM.switch(_falling)
			STATE_SHOOT:
				ANIM.switch(_shoot)
			STATE_DIE:
				ANIM.switch(_die)
			STATE_WINNER:
				ANIM.switch(_winner)
			STATE_TRAPPED:
				ANIM.switch(_trapped)
			STATE_RESPAWN:
				ANIM.switch(_respawn)
			_:
				ANIM.switch(_idle)
	stop_timer = 0.0

# ------------------------------------------------
# Основной метод движения
# ------------------------------------------------

func move(delta: float) -> void:
	if ANIM and ANIM.Body_link:
		ANIM.process(delta)
	
	if tube_jump_delay > 0:
		tube_jump_delay -= 1
	
	if movement_delay > 0:
		movement_delay -= 1
		return
	else:
		movement_delay = 1
	
	if state == STATE_FALLING:
		process_falling(delta)
		return
	
	var is_moving:bool = false
	if y_dir != 0:
		if y_offset == 0:
			if is_solid_cell(xi, yi + y_dir) or (y_dir < 0 and (current_cell == G.Tile.PIT or G.GAME.GRID[yi + y_dir][xi] == G.Tile.PIT)):
				y_dir = 0
				if ANIM.anim_speed != 0:
					ANIM.pause()
			else:
				if y_dir < 0:
					if current_cell != G.Tile.LADDER:
						y_dir = 0
						if ANIM.anim_speed != 0:
							ANIM.pause()
	else:
		# stop animation - key - isn't pressed~
		if ANIM.anim_speed > 0:
			ANIM.pause()
	
	var move_vertically:bool = false
	if y_dir != 0:
		if y_dir > 0:
			# moving - DOWN~
			if state == STATE_WALK_TUBE:
				if current_cell == G.Tile.TUBE:
					if tube_jump_delay == 0:
						# check cell below~
						var below_cell:int = G.GAME.GRID[yi + 1][xi]
						if below_cell < G.Tile.LADDER: # LADDER (3), BRICKS (4), SOLID (5) — опора
							# can jump down~
							enter_state(STATE_FALLING)
							return
			
			if state == STATE_WALK_LADDER:
				y_offset += y_dir * move_speed
				if y_offset > 8:
					# enter next cell~
					yi += y_dir
					y += G.Box_W * y_dir
					y_offset -= G.Box_W * y_dir
					update_cell_info()
				else:
					if y_offset == 0:
						if current_cell < G.Tile.LADDER:
							if current_cell == G.Tile.TUBE:
								# grab tube~
								enter_state(STATE_WALK_TUBE)
								ANIM.pause()
								return
							else:
								enter_state(STATE_FALLING)
								return
				
				move_vertically = true
			else:
				# ladder movement~ start~ move down~
				if current_cell < G.Tile.BRICKS or current_cell == G.Tile.WIN_LADDER: # Empty / Tube / Ladder
					var below_cell:int = G.GAME.GRID[yi + 1][xi]
					var can_change_state:bool = false
					
					if current_cell == G.Tile.LADDER:
						can_change_state = true
					else:
						# Any ladder - real or winning - under the feet may
						# be stepped onto and climbed down from a walkable
						# cell: air, a dug hole, a false brick (PIT, walked
						# through like air) or a tube / win-ladder tile.
						var ladder_below:bool = below_cell == G.Tile.LADDER or below_cell == G.Tile.WIN_LADDER
						if current_cell == G.EMPTY_CELL or current_cell == G.Tile.TRAP or current_cell == G.Tile.PIT:
							can_change_state = ladder_below
						else:
							if current_cell == G.Tile.TUBE or current_cell == G.Tile.WIN_LADDER:
								can_change_state = ladder_below
					
					if can_change_state: # LADDER (3), BRICKS (4), SOLID (5) — опора
						enter_state(STATE_WALK_LADDER)
						return
			
		else: # y_dir < 0
			if state == STATE_WALK_LADDER:
				y_offset += y_dir * move_speed
				if y_offset < -6:
					# enter next cell~
					yi += y_dir
					y += G.Box_W * y_dir
					y_offset -= G.Box_W * y_dir
					update_cell_info()
				else:
					if y_offset == 0:
						if current_cell < G.Tile.LADDER:
							if current_cell == G.Tile.TUBE:
								# grab tube~
								enter_state(STATE_WALK_TUBE)
								ANIM.pause()
								return
							else:
								ANIM.pause()
								return
				move_vertically = true
			else:
				# ladder movement~ start~ move up~
				if current_cell < G.Tile.BRICKS: # Empty / Tube / Ladder
					enter_state(STATE_WALK_LADDER)
					return
	
	if move_vertically:
		if x_offset == 0:
			pass
		else: # align by x-axis~
			if x_offset > 0:
				x_offset -= move_speed
			else:
				x_offset += move_speed
		
		if state == STATE_WALK_LADDER:
			ANIM.resume()
		
		position.x = x + x_offset
		position.y = y + y_offset
		
		return
	
	# move horizontally
	if x_dir != 0:
		# A false brick (PIT) hides an empty cell: pass it from any side.
		if x_offset == 0:
			if is_solid_cell(xi + x_dir, yi):
				x_dir = 0
				if ANIM.anim_speed != 0:
					ANIM.pause()
	else:
		# stop animation - key - isn't pressed~
		
		if state == STATE_IDLE:
			pass
		else:
			if ANIM.anim_speed > 0:
				ANIM.pause()
				if state == STATE_WALK_FLOOR:
					walk_to_idle_delay = 0
			else:
				if state == STATE_WALK_FLOOR:
					if walk_to_idle_delay < walk_to_idle_delay_MAX:
						walk_to_idle_delay += 1
					else:
						walk_to_idle_delay = 0 
						enter_state(STATE_IDLE) # enter the state after delay~
	
	if x_dir != 0:
		x_offset += x_dir * move_speed
		is_moving = true
		
		if y_offset == 0 or preserve_vertical_offset:
			pass
		else: # align by y-axis~
			if y_offset > 0:
				y_offset -= move_speed
			else:
				y_offset += move_speed
		
		# check if Char cross the border~
		var cross_cell_border:bool = false
		if x_dir > 0:
			if x_offset > 8:
				x_offset -= G.Box_W
				cross_cell_border = true
		else:
			if x_offset < -8:
				x_offset += G.Box_W
				cross_cell_border = true
		
		if cross_cell_border:
			xi += x_dir
			x += G.Box_W * x_dir
			update_cell_info()
		
			# start falling~ if we move horizontally~ and there's no sloid floor underfeet - statr falling~
			var can_fall:bool = false
			if current_cell > G.Tile.PIT:
				can_fall = false
			else:
				var below_cell:int = G.GAME.GRID[yi + 1][xi]
				if below_cell < G.Tile.LADDER:
					# A bot's head is a floor characters run across.
					can_fall = G.GAME.bot_head_at(Vector2i(xi, yi + 1), self) == null
			
			if can_fall:
				y_offset += move_speed # ?? 2 or 1 ???
				enter_state(STATE_FALLING) # enter if not in the state~
			else:
				if current_cell == G.Tile.TUBE:
					# grab tube~
					if state != STATE_WALK_TUBE:
						enter_state(STATE_WALK_TUBE) # enter if not in the state~
				else:
					# walk floor
					if state != STATE_WALK_FLOOR:
						enter_state(STATE_WALK_FLOOR) # enter if not in the state~
	
	if is_moving:
		if state == STATE_IDLE or state == STATE_WALK_LADDER:
			enter_state(STATE_WALK_FLOOR) # enter if not in the state~
		else:
			ANIM.resume() # play animation if - in the state~
	
	position.x = x + x_offset
	position.y = y + y_offset

# ------------------------------------------------
# Обработка падения
# ------------------------------------------------
func process_falling(delta: float) -> void:
	# Check support before crossing into the next cell, including when the
	# fall began inside a hole or a brick regenerated during the fall.
	# A trapped bot acts as temporary floor; so does any live bot's head -
	# a falling bot lands on the head below instead of gluing into it.
	# The side column counts too when the body is off-center: a diagonal
	# landing on another bot must rest on its head, never inside it.
	var head_support:bool = G.GAME.trapped_bot_at(Vector2i(xi, yi + 1)) or G.GAME.bot_head_at(Vector2i(xi, yi + 1), self) != null
	# The side column only counts while the body still hangs over it AND is
	# not already walking away from it: otherwise a character who runs off
	# a bot's head keeps landing on the head it just left and hovers over
	# empty air (the "as if another bot stood there" bug).
	if not head_support and x_offset != 0 and (x_dir == 0 or signi(x_dir) == signi(x_offset)):
		var side_xi:int = xi + signi(x_offset)
		head_support = G.GAME.trapped_bot_at(Vector2i(side_xi, yi + 1)) or G.GAME.bot_head_at(Vector2i(side_xi, yi + 1), self) != null
	if y_offset >= 0 and (is_solid_cell(xi, yi + 1) or head_support):
		y_offset = 0
		position.y = y
		if x_dir == 0:
			enter_state(STATE_IDLE)
		else:
			enter_state(STATE_WALK_FLOOR)
		return
	y_offset += fall_speed

	if x_offset != 0 and not preserve_horizontal_offset:
		if x_offset > 0:
			x_offset -= move_speed
		else:
			x_offset += move_speed

	if y_offset >= G.Box_W:
		yi += 1
		y += G.Box_W
		y_offset = 0
		update_cell_info()
		
		if current_cell == G.Tile.TUBE: # grab tube~
			enter_state(STATE_WALK_TUBE)
			if x_dir == 0:
				ANIM.pause()
		else:
			if current_cell == G.Tile.TRAP:
				if playable:
					var below_cell:int = G.GAME.GRID[yi + 1][xi]
					if below_cell > G.Tile.TUBE: # LADDER (3), BRICKS (4), SOLID (5) — опора
						if x_dir == 0:
							enter_state(STATE_IDLE)
						else:
							enter_state(STATE_WALK_FLOOR)
				else:
					# enter Trapped state~
					enter_state(STATE_TRAPPED)
					(self as Bot_class).begin_trap_escape()
					G.GAME.GRID[yi][xi] = G.Tile.SOLID
					if !playable: # BOT case - if has gold~ in his posket
						if (self as Bot_class).gold_pocket == 1:
							var trapped_bot:Bot_class = self as Bot_class
							# The box goes on the cell above the hole, or on
							# the first legal cell above it - never inside a
							# ladder, never onto another box, never in the
							# air. With nowhere legal to put it the bot keeps
							# the box in its pocket and leaves the room with
							# it, which is better than a floating pile.
							var new_Gold_pos_index:Vector2i = Vector2i(xi, maxi(yi - 1, 0))
							for _drop_try:int in range(3):
								if trapped_bot.gold_drop(new_Gold_pos_index):
									break
								new_Gold_pos_index.y = maxi(new_Gold_pos_index.y - 1, 0)
						
			else:
				var below_cell:int = G.GAME.GRID[yi + 1][xi]
				if below_cell > G.Tile.TUBE: # LADDER (3), BRICKS (4), SOLID (5) — опора
					if x_dir == 0:
						enter_state(STATE_IDLE)
					else:
						enter_state(STATE_WALK_FLOOR)
				else:
					pass # continue - falling~

	position.x = x + x_offset
	position.y = y + y_offset
