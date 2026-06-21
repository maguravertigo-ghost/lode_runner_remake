## Player class ~ for game user
class_name Hero_class
extends Character_class

# params~
var gold_collected:int = G.ZERO

var falling_speed:int = 1
var walk_speed:int = 2

var temp_x_offset:int
var temp_y_offset:int

var cell_move_delay_MAX:int = 1; # 6;//9;
var cell_move_delay:int = cell_move_delay_MAX;

var walk_to_idle_delay_MAX:int = 10
var walk_to_idle_delay:int = walk_to_idle_delay_MAX

var tube_jump_delay_MAX:int = 8;
var tube_jump_delay:int = tube_jump_delay_MAX;

var shooting_state_delay_MAX:int = 16;
var shooting_state_delay:int = shooting_state_delay_MAX;

# animation names~
var _idle:StringName = &"idle"
var _walk_floor:StringName = &"walk_floor"
var _walk_ladder:StringName = &"walk_ladder"
var _walk_tube:StringName = &"walk_tube"
var _falling:StringName = &"falling"
var _shoot:StringName = &"shoot"
var _die:StringName = &"die"
var _winner:StringName = &"winner"

# methods~
func _ready() -> void:
	state = undefined
	
	x = position.x
	y = position.y
	
	# add animations~
	ANIM.Body_link = Body
	
	ANIM.ADD_Anim_Layer(_idle, 0, 1, 0.015)
	ANIM.ADD_Anim_Layer(_walk_floor, 0, 3, 0.45)
	ANIM.ADD_Anim_Layer(_walk_ladder, 0, 3, 0.45)
	ANIM.ADD_Anim_Layer(_walk_tube, 0, 3, 0.45)
	ANIM.ADD_Anim_Layer(_falling, 0, 3, 0.35)
	ANIM.ADD_Anim_Layer(_shoot, 0, 1, 0.45, true)
	ANIM.ADD_Anim_Layer(_die, 0, 7, 0.15, true)
	ANIM.ADD_Anim_Layer(_winner, 0, 3, 0.15)
	
	ANIM.switch(_die)
	#ANIM.switch(_idle)
	
	# init~ CAM position~
	G.CAM.start_position()

# state machine~
func _process(_delta: float) -> void:
	# ~ check if ~ state = undefined
	ANIM.process()
	
	if state == undefined:
		check_is_landing()
	else:
		# automated motion~
		if state == falling:
			y_offset += falling_speed
			if x_offset != G.ZERO:
				if x_offset < G.ZERO:
					x_offset += walk_speed
				else:
					x_offset -= walk_speed
			
			if y_offset == G.Box_W:
				y += G.Box_W
				yi += G.ONE
				y_offset = G.ZERO
				
				#prints("falling~")
				check_is_landing()
			
			position.x = x + x_offset
			position.y = y + y_offset
			
			G.CAM.update_position()
		else:
			if cell_move_delay < cell_move_delay_MAX:
				cell_move_delay += G.ONE
				return
			else:
				cell_move_delay = G.ZERO
			
			# DEVELOPER'S NOTE:
			# falling - is working~ ok~
			# при нажатии клавиш - перемещаем персонажа
			# при перемещении - проверяем смену стэйта и соответственно анимации
			# Этапы обработки: 
			# Начало движения: - от центра ячейки - определяем препятствия и начинаем движение 
			# Продолжение движения: - кнопка зажата - продолжаем идти
			# Переход в следующую клетку: - достигнут край след. клетки - выполняем переход
			# Остановка движения: - кнопка отпущена - меняем стэйт
			
			# usual movement - player controlled~
			is_moving_X = true
			is_moving_Y = true
			
			x_DIR = G.FLAGS.LEFT + G.FLAGS.RIGHT
			y_DIR = G.FLAGS.UP + G.FLAGS.DOWN
			
			# ---- НОВЫЙ БЛОК: немедленное переключение состояния при начале движения ----
			if x_DIR != G.ZERO:
				if state != walk_floor and state != walk_tube and state != walk_ladder:
					# Проверка стены
					var wall_ahead = false
					if x_DIR > 0:
						wall_ahead = next_cell_is_solid(xi + 1, yi)
					else:
						wall_ahead = next_cell_is_solid(xi - 1, yi)
					if not wall_ahead:
						# Выбор типа ходьбы на основе текущей ячейки
						if current_cell == G.Tile.TUBE:
							state = walk_tube
							ANIM.switch(_walk_tube)
						elif current_cell == G.Tile.LADDER:
							state = walk_ladder
							ANIM.switch(_walk_ladder)
						else:
							state = walk_floor
							ANIM.switch(_walk_floor)
				# Если уже идём, но направление изменилось, можно перезапустить анимацию (опционально)
				elif (x_DIR > 0 and face_DIR != 1) or (x_DIR < 0 and face_DIR != -1):
					# Сменили направление – перезапускаем анимацию, чтобы не было задержки
					ANIM.switch(_walk_floor)  # или текущий тип ходьбы
			# ---- КОНЕЦ НОВОГО БЛОКА ----
			
			if x_DIR == G.ZERO:
				is_moving_X = false # is not moving~ by x-axis
				#if walk_to_idle_delay > G.ZERO:
					#walk_to_idle_delay -= G.ONE
				#else:
					#if state == idle:
						#Body.play("idle")
				
				match state:
					walk_floor:
						state = idle
						ANIM.switch(_idle)
						#Body.set_frame_and_progress(0, 0.0)
					walk_tube:
						if Body.animation != "walk_tube":
							ANIM.switch(_walk_tube)
						ANIM.pause()
				
				if current_cell == G.EMPTY_CELL:
					var cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
					if cell_value < G.Tile.LADDER:
						Character_class.check_for_falling(self)
				
				#if state == walk_floor:
					#if current_cell == G.EMPTY_CELL:
						#var cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
						#if cell_value < G.Tile.LADDER:
							#Character_class.check_for_falling(self)
						#else:
							#state = idle
							#Body.pause()
							#walk_to_idle_delay = walk_to_idle_delay_MAX
							##cell_move_delay = cell_move_delay_MAX
					#else:
						#state = idle
						#Body.pause()
						#walk_to_idle_delay = walk_to_idle_delay_MAX
						##cell_move_delay = cell_move_delay_MAX
				#else:
					#if state != walk_ladder:
						#if current_cell == G.Tile.TUBE:
							#Body.play("walk_tube")
						#Body.pause()
			
			if y_DIR == G.ZERO:
				is_moving_Y = false # is not moving~ by y-axis
				if state == walk_ladder:
					ANIM.pause()
			
			#at_center_of_cell = false
			#if x_offset == G.ZERO:
				#if y_offset == G.ZERO:
					#at_center_of_cell = true
			
			if is_moving_X:
				temp_x_offset = x_offset
				x_offset += walk_speed * x_DIR
				if current_cell == G.Tile.LADDER:
					if y_offset != G.ZERO:
						if y_offset < G.ZERO:
							y_offset += walk_speed
						else:
							y_offset -= walk_speed
				
				if x_DIR > G.ZERO: # move right~
					Character_class.change_face_DIR(self, x_DIR)
					if temp_x_offset == G.ZERO:
						# test for wall~
						if next_cell_is_solid(xi + x_DIR, yi):
							x_offset = temp_x_offset # hit solid block - horizontally~
							Wall_hit()
						else:
							Start_walk_floor()
					else:
						if x_offset > 8:
							x_offset = -6
							xi += x_DIR
							x += G.Box_W * x_DIR
							Character_class.update_current_cell(self)
							
							Resolve_Horizontal_move()
				else: # move left~
					Character_class.change_face_DIR(self, x_DIR)
					if temp_x_offset == G.ZERO:
						# test for wall~
						if next_cell_is_solid(xi + x_DIR, yi):
							x_offset = temp_x_offset # hit solid block - horizontally~
							Wall_hit()
						else:
							Start_walk_floor()
					else:
						if x_offset < -8:
							x_offset = 6
							xi += x_DIR
							x += G.Box_W * x_DIR
							Character_class.update_current_cell(self)
							
							Resolve_Horizontal_move()
			else:
				if is_moving_Y:
					temp_y_offset = y_offset
					if state == walk_ladder:
						y_offset += walk_speed * y_DIR
						
						if x_offset != G.ZERO:
							if x_offset > G.ZERO:
								x_offset -= walk_speed
							else:
								x_offset += walk_speed
					
					if y_DIR > G.ZERO: # move down~
						if temp_y_offset == G.ZERO: # at cell center~
							# test for wall~
							if next_cell_is_solid(xi, yi + y_DIR):
								y_offset = temp_y_offset
								ANIM.pause()
							else:
								if state == walk_tube:
									state = falling
									ANIM.switch(_falling)
								else:
									if current_cell == G.EMPTY_CELL:
										var cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
										if cell_value == G.Tile.LADDER:
											state = walk_ladder
											ANIM.switch(_walk_ladder)
									else:
										Start_walk_ladder()
						else:
							if y_offset > 8:
								y_offset = -6
								yi += y_DIR
								y += G.Box_W * y_DIR
								Character_class.update_current_cell(self)
								
								if current_cell == G.EMPTY_CELL:
									state = falling
									ANIM.switch(_falling)
					else: # move up~
						if temp_y_offset == G.ZERO:
							# test for wall~
							if next_cell_is_solid(xi, yi + y_DIR):
								y_offset = temp_y_offset
								ANIM.pause()
							else:
								if current_cell == G.EMPTY_CELL:
									y_offset = temp_y_offset
								else:
									Start_walk_ladder()
						else:
							if y_offset < -8:
								y_offset = 6
								yi += y_DIR
								y += G.Box_W * y_DIR
								Character_class.update_current_cell(self)
								
								if current_cell == G.EMPTY_CELL:
									ANIM.pause()
								else:
									if current_cell == G.Tile.TUBE:
										state = walk_tube
										ANIM.switch(_walk_tube)
										ANIM.pause()
			
			
			position.x = x + x_offset
			position.y = y + y_offset
			
			G.CAM.update_position()

func Resolve_Horizontal_move() -> void:
	if state == walk_tube:
		if current_cell != G.Tile.TUBE:
			var cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
			if cell_value < G.Tile.LADDER:
				Character_class.check_for_falling(self)
			else:
				state = walk_floor
				ANIM.switch(_walk_floor)
	else:
		if state == walk_floor:
			if current_cell == G.Tile.TUBE:
				state = walk_tube
				ANIM.switch(_walk_floor)
			else:
				if current_cell == G.EMPTY_CELL:
					var cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
					if cell_value < G.Tile.LADDER:
						Character_class.check_for_falling(self)
		else:
			if state == walk_ladder:
				var cell_value:int = G.GAME.GRID[yi][xi]
				if cell_value == G.EMPTY_CELL:
					x_offset = temp_x_offset

func check_is_landing() -> void:
	var cell_value:int = G.GAME.GRID[yi][xi]
	#prints("# check_is_landing()~",Vector2i(xi,yi)," cell_value: ", G.cell_value_to_String(cell_value))
	
	#current_cell_value = G.cell_value_to_String(cell_value)
	
	if cell_value == EMPTY_CELL:
		# we are in the empty cell~
		# check floor~
		var underfeet_cell_value:int = G.GAME.GRID[yi + G.ONE][xi]
		#prints("# state machine~ underfeet_cell_value: ", underfeet_cell_value)
		if underfeet_cell_value > G.Tile.TUBE:
			state = idle
			ANIM.switch(_idle)
			Character_class.update_current_cell(self)
		else:
			state = falling
			ANIM.switch(_falling)
			Character_class.update_current_cell(self)
	else:
		if cell_value == G.Tile.TUBE:
			# grab the tube~
			state = walk_tube
			ANIM.switch(_walk_tube)
			ANIM.pause() # stop animation~
			Character_class.update_current_cell(self)

func next_cell_is_solid(param_xi:int, param_yi:int) -> bool:
	var cell_value:int = G.GAME.GRID[param_yi][param_xi]
	
	if cell_value > G.Tile.LADDER:
		return true
	
	return false

func Start_walk_ladder() -> void:
	if current_cell == G.Tile.LADDER:
		state = walk_ladder
		ANIM.switch(_walk_ladder)

func Start_walk_floor() -> void:
	if current_cell == G.Tile.TUBE:
		state = walk_tube
		ANIM.switch(_walk_tube)
	else:
		state = walk_floor
		ANIM.switch(_walk_floor)

func Wall_hit() -> void:
	if current_cell == G.Tile.TUBE:
		Body.pause()
	else:
		state = idle
		ANIM.switch(_walk_floor)
		ANIM.frame = 2
		ANIM.pause()
