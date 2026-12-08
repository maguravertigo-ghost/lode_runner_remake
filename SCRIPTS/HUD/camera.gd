## Stage CAMERA class
class_name CAMERA_class
extends Node2D

# params
@export var Stage_TileMap_layer:TileMapLayer
@export var Frame_Container:Panel

var x:int
var y:int

var L:int
var T:int
var R:int
var B:int

var cx:int
var cy:int

var center_x:int
var center_y:int

var x_offset:int
var y_offset:int

var W:int
var H:int

var hW:int
var hH:int

var pt_0:Vector2
var pt_1:Vector2

# BOUNDS
var L_bound:int
var T_bound:int
var R_bound:int
var B_bound:int

# dead zone
var L_shelf:int
var T_shelf:int
var R_shelf:int
var B_shelf:int

var x_Radius:int = 30
var y_Radius:int = 10

var shift:int

@export var CONTROLS:Controls_HUD_class
var Debug_draw_grid:bool = false

# constructor
func _ready() -> void:
	var path_overlay:Node2D = preload("res://SCRIPTS/HUD/bot_paths_overlay.gd").new()
	path_overlay.z_index = 100
	add_child(path_overlay)
	var container_base_size:Vector2 = Frame_Container.custom_minimum_size
	var container_scale:Vector2 = Vector2.ONE #Frame_Container.scale
	W = container_base_size.x * container_scale.x
	H = container_base_size.y * container_scale.y
	hW = W / 2.0
	hH = H / 2.0
	
	configure_room_bounds()
	
	#queue_redraw()

func configure_room_bounds() -> void:
	# Room coordinates are normalized to the detected upper-left corner.
	L_bound = 0
	# Keep the hidden headroom row above the camera's fixed ceiling.
	var top_row:int = G.GAME.visible_top_row if is_instance_valid(G.GAME) else 1
	T_bound = -top_row * G.Box_W
	R_bound = mini(0, W - G.Columns * G.Box_W)
	B_bound = mini(T_bound, H - G.Rows * G.Box_W)

func update_Dead_Zone() -> void:
	L_shelf = position.x + hW - x_Radius
	T_shelf = position.y + hH - y_Radius
	R_shelf = position.x + hW + x_Radius
	B_shelf = position.y + hH + y_Radius

func start_position() -> void:
	position.x = 0.0 - G.Player.position.x + hW
	position.y = 0.0 - G.Player.position.y + hH
	
	if position.x > L_bound:
		position.x = L_bound
	else:
		if position.x < R_bound:
			position.x = R_bound
	
	if position.y > T_bound:
		position.y = T_bound
	else:
		if position.y < B_bound:
			position.y = B_bound
	
	update_Dead_Zone()
	

func update_position() -> void:
	# 1. Вычисляем оффсет игрока от центра экрана (мировые координаты)
	var offset_x = position.x + G.Player.position.x - hW
	var offset_y = position.y + G.Player.position.y - hH

	var moved = false
	var new_x = position.x
	var new_y = position.y

	# 2. Обработка по оси X – вычисляем необходимую коррекцию
	if offset_x > x_Radius:
		var correction = offset_x - x_Radius   # на сколько пикселей игрок пересёк правую границу зоны
		# Двигаем камеру влево (уменьшаем position.x), но не дальше левой границы R_bound
		if position.x - correction < R_bound:
			new_x = R_bound
		else:
			new_x = position.x - correction
		moved = true
	elif offset_x < -x_Radius:
		var correction = -x_Radius - offset_x   # положительное число, на сколько пересёк левую границу
		if position.x + correction > L_bound:
			new_x = L_bound
		else:
			new_x = position.x + correction
		moved = true

	# 3. Обработка по оси Y
	if offset_y > y_Radius:
		var correction = offset_y - y_Radius
		if position.y - correction < B_bound:
			new_y = B_bound
		else:
			new_y = position.y - correction
		moved = true
	elif offset_y < -y_Radius:
		var correction = -y_Radius - offset_y
		if position.y + correction > T_bound:
			new_y = T_bound
		else:
			new_y = position.y + correction
		moved = true

	# 4. Применяем изменения, если камера сдвинулась
	if moved:
		position.x = new_x
		position.y = new_y

		# Обновляем переменные для рисования
		L = -position.x
		T = -position.y
		R = L + W
		B = T + H
		cx = L + hW
		cy = T + hH
		update_Dead_Zone()
		queue_redraw()
#
func _draw() -> void:
	if not G.GAME.gameplay_active:
		return
	
	if CONTROLS.Debug_draw_Holes:
		if G.GAME.HOLES_ARR.size() > 0:
			for Hole_delay_obj:Hole_delay_counter_class in G.GAME.HOLES_ARR:
				if Hole_delay_obj == null:
					pass
				else:
					var index_pos:Vector2i = Hole_delay_obj.index_pos
					pt_0 = Vector2(index_pos.x * G.Box_W, index_pos.y * G.Box_W)
					pt_1 = Vector2(G.Box_W, G.Box_W)
					draw_rect(Rect2(pt_0, pt_1), Color.RED, false, 0.5)
	
	if !Debug_draw_grid:
		return
	
	pt_0 = Vector2(L,T)
	pt_1 = Vector2(R,B)
	draw_line(pt_0, pt_1, Color.YELLOW, 1)
	
	pt_0 = Vector2(R,T)
	pt_1 = Vector2(L,B)
	draw_line(pt_0, pt_1, Color.YELLOW, 1)
	
	pt_0 = Vector2(cx,cy)
	
	pt_1 = Vector2(cx,cy - 50)
	draw_line(pt_0, pt_1, Color.RED, 1)
	pt_1 = Vector2(cx,cy + 50)
	draw_line(pt_0, pt_1, Color.RED, 1)
	pt_1 = Vector2(cx - 50,cy)
	draw_line(pt_0, pt_1, Color.RED, 1)
	pt_1 = Vector2(cx + 50,cy)
	draw_line(pt_0, pt_1, Color.RED, 1)
	
	var x_pos:float = 0 - position.x + hW
	var y_pos:float = 0 - position.y + hH
	pt_0 = Vector2(x_pos - x_Radius, y_pos - y_Radius)
	pt_1 = Vector2(x_Radius * 2, y_Radius * 2)
	draw_rect(Rect2(pt_0, pt_1), Color.SKY_BLUE, false, 1)
	
	
	
	
