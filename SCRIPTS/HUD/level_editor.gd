## Secret level editor: a full-viewport room view with an options-style
## window stack. The windows follow the agreed flow:
##   TOP      NEW STAGE / CHOOSE STAGE / (gap) / BACK
##   STAGE    STAGE n / EDIT STAGE / TEST STAGE / (gap) / BACK
##   EDITOR   STAGE n EDITOR / SAVE STAGE / DISCARD CHANGES / (gap) / BACK
##   CONFIRM  CONFIRM SAVING or CONFIRM DISCARD / (gap) / YES / NO
##            (existing stages hint "stage n exists / saving will rewrite
##            data" or "stage will / remains unchanged" at the bottom)
##   SAVED    STAGE SAVED / (gap) / BACK
##   TEST     CONTINUE / (gap) / BACK   (pops up over a running test)
## With no window open the editor draws a faint 1px grid and a blinking
## square cursor. Arrows move the cursor and the camera follows it like
## the hero does; shoot-left places one tile, shoot-right is a held pen
## that draws a line, SELECT opens the tile picker (again to close).
## NEW STAGE auto-numbers the level; levels are saved to user://levels/
## as v3 files that override the bundled map of the same number.
class_name LevelEditor_class
extends Control

signal closed
signal test_requested(data:Dictionary)
signal test_resumed
signal test_exited

enum Win { NONE, TOP, STAGE, EDITOR, CONFIRM, SAVED, PICKER, TEST }

const LETTER:float = 10.0
const WIDTH_RATIO:float = 0.8
const PANEL_H:float = 152.0
const ROW_SLOTS:int = 5
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const PANEL_COLOR:Color = Color(0.32, 0.32, 0.32)
const BORDER_COLOR:Color = Color.WHITE
const HINT_COLOR:Color = Color(0.8, 0.8, 0.8)
const GRID_COLOR:Color = Color(0.28, 0.28, 0.28, 0.5)
const OPEN_LOCK_SECONDS:float = 0.2
const CURSOR_BLINK_MSEC:int = 800
const REPEAT_DELAY:float = 0.3
const REPEAT_RATE:float = 0.1
const MAX_STAGE_NUMBER:int = 9999
# Stage-number ramp: hold left/right to flip faster (same curve as the
# level select screen: 0.35s first repeat, then 0.22 down to 0.06).
const NUM_REPEAT_DELAY:float = 0.35
const NUM_REPEAT_START:float = 0.22
const NUM_REPEAT_MIN:float = 0.06
const NUM_REPEAT_RAMP:float = 1.2

# Slot 0 is the eraser; the rest are the .lvl tile values (no TRAP - it
# is runtime state, never level data).
const PALETTE:Array = [-1, 1, 2, 3, 4, 5, 6, 7, 8, 9]

var win:int = Win.NONE
var confirm_saving:bool = true
var selection:int = 0
var rows:Array[String] = []
var selectable:Array[int] = []
var input_lock:float = 0.0
var repeat_timer:float = 0.0
var repeat_active:bool = false
var num_hold_time:float = 0.0
var num_repeat_timer:float = 0.0

var stage_number:int = 1
var stage_exists:bool = false
var choose_mode:bool = false
var data:Dictionary = {}
var cursor:Vector2i = Vector2i(0, 0)
var tile_index:int = 0
var brush_on:bool = false
var last_painted:Vector2i = Vector2i(-1, -1)

var row_labels:Array[PixelFont] = []
var hint_label:PixelFont
var level_library:LevelLibrary

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4090
	level_library = G.GAME.level_library
	for index:int in ROW_SLOTS:
		var label:PixelFont = PixelFont.new()
		label.char_size = Vector2(LETTER, LETTER)
		label.spacing = -1
		label.horizontal_alignment = -1
		label.vertical_alignment = -1
		label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		row_labels.append(label)
	hint_label = PixelFont.new()
	hint_label.char_size = Vector2(LETTER, LETTER)
	hint_label.spacing = 0
	hint_label.line_spacing = 2
	hint_label.horizontal_alignment = -1
	hint_label.vertical_alignment = 1
	hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)
	hide()

func open() -> void:
	data = level_library.empty_level()
	stage_number = level_library.next_free_number()
	stage_exists = false
	choose_mode = false
	tile_index = 0
	_show_window(Win.TOP)
	render_room()
	_show_room_top_left()
	show()
	input_lock = OPEN_LOCK_SECONDS

# ------------------------------------------------------------------ room

func render_room() -> void:
	G.GAME.install_level_data(data)
	G.GAME.configure_room()
	G.CAM.configure_room_bounds()
	G.GAME.Stage_TILES.show()
	G.GAME.level_objects.hide()
	G.GAME.pixel_font.hide()

func _show_room_top_left() -> void:
	G.CAM.position = Vector2(G.CAM.L_bound, G.CAM.T_bound)

func update_editor_camera() -> void:
	var cam = G.CAM
	var target:Vector2 = Vector2((cursor.x + 1) * G.Box_W + G.Box_W / 2.0, (cursor.y + 1) * G.Box_W + G.Box_W / 2.0)
	var offset_x:float = cam.position.x + target.x - cam.hW
	var offset_y:float = cam.position.y + target.y - cam.hH
	var new_x:float = cam.position.x
	var new_y:float = cam.position.y
	if offset_x > cam.x_Radius:
		new_x = maxf(cam.position.x - (offset_x - cam.x_Radius), cam.R_bound)
	elif offset_x < -cam.x_Radius:
		new_x = minf(cam.position.x + (-cam.x_Radius - offset_x), cam.L_bound)
	if offset_y > cam.y_Radius:
		new_y = maxf(cam.position.y - (offset_y - cam.y_Radius), cam.B_bound)
	elif offset_y < -cam.y_Radius:
		new_y = minf(cam.position.y + (-cam.y_Radius - offset_y), cam.T_bound)
	cam.position.x = new_x
	cam.position.y = new_y

# ---------------------------------------------------------------- windows

func _show_window(which:int) -> void:
	win = which
	selection = 0
	rows.clear()
	selectable.clear()
	match which:
		Win.TOP:
			rows = ["NEW STAGE", "CHOOSE STAGE", "", "BACK"]
			selectable = [0, 1, 3]
		Win.STAGE:
			rows = ["STAGE %d" % stage_number, "EDIT STAGE", "TEST STAGE", "", "BACK"]
			selectable = [0, 1, 2, 4]
		Win.EDITOR:
			rows = ["STAGE %d EDITOR" % stage_number, "SAVE STAGE", "DISCARD CHANGES", "", "BACK"]
			selectable = [1, 2, 4]
		Win.CONFIRM:
			rows = ["CONFIRM SAVING" if confirm_saving else "CONFIRM DISCARD", "", "YES", "NO"]
			selectable = [2, 3]
		Win.SAVED:
			rows = ["STAGE SAVED", "", "BACK"]
			selectable = [2]
		Win.TEST:
			rows = ["CONTINUE", "", "BACK"]
			selectable = [0, 2]
	_refresh()
	queue_redraw()

func _refresh() -> void:
	var windowed:bool = win != Win.NONE and win != Win.PICKER
	for index:int in ROW_SLOTS:
		var text:String = rows[index] if index < rows.size() else ""
		var focused:bool = selectable.size() > 0 and selection < selectable.size() and selectable[selection] == index
		row_labels[index].set_text(text, Color.WHITE if focused else ITEM_COLOR)
		row_labels[index].visible = windowed
	hint_label.visible = windowed
	if win == Win.CONFIRM and stage_exists:
		if confirm_saving:
			hint_label.set_text("stage %d exists\nsaving will rewrite data" % stage_number, HINT_COLOR)
		else:
			hint_label.set_text("stage will\nremains unchanged", HINT_COLOR)
	else:
		hint_label.set_text("", HINT_COLOR)
	queue_redraw()

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if win == Win.NONE:
		_process_edit(delta)
		queue_redraw()
		return
	if win == Win.PICKER:
		_process_picker()
		queue_redraw()
		return
	if win == Win.TEST:
		_process_test()
		return
	_process_menu(delta)

func _pressed(action:String) -> bool:
	return Input.is_action_just_pressed(action) or Input.is_action_just_pressed("ui_" + action)

func _held(action:String) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_pressed("ui_" + action)

func _accept_pressed() -> bool:
	return Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept")

func _process_menu(delta:float) -> void:
	# Stage-number browsing: hold left/right to flip faster and wrap
	# around through the lowest and highest existing number.
	if win == Win.STAGE and selectable[selection] == 0 and choose_mode:
		var left_held:bool = Input.is_action_pressed("left") or Input.is_action_pressed("ui_left")
		var right_held:bool = Input.is_action_pressed("right") or Input.is_action_pressed("ui_right")
		if left_held != right_held:
			var step:int = 1 if right_held else -1
			if _pressed("left") or _pressed("right"):
				_change_number(step)
				num_hold_time = 0.0
				num_repeat_timer = NUM_REPEAT_DELAY
				return
			num_hold_time += delta
			num_repeat_timer -= delta
			if num_repeat_timer <= 0.0:
				_change_number(step)
				num_repeat_timer = lerpf(NUM_REPEAT_START, NUM_REPEAT_MIN, clampf(num_hold_time / NUM_REPEAT_RAMP, 0.0, 1.0))
			return
		num_hold_time = 0.0
		num_repeat_timer = 0.0
	if _pressed("up"):
		selection = (selection + selectable.size() - 1) % selectable.size()
		_refresh()
	elif _pressed("down"):
		selection = (selection + 1) % selectable.size()
		_refresh()
	elif _pressed("left") or _pressed("right"):
		if win == Win.CONFIRM:
			selection = (selection + 1) % selectable.size()
			_refresh()
	elif _accept_pressed():
		_accept()

func _accept() -> void:
	var row:int = selectable[selection]
	match win:
		Win.TOP:
			if row == 0:
				_enter_stage(level_library.next_free_number(), true)
			elif row == 1:
				choose_mode = true
				var start_number:int = stage_number
				if is_instance_valid(G.Player) and G.GAME.LEVEL > 0:
					start_number = G.GAME.LEVEL
				elif not level_library.level_numbers.is_empty():
					start_number = level_library.level_numbers[0]
				_enter_stage(start_number, false)
			elif row == 3:
				closed.emit()
		Win.STAGE:
			if row == 1:
				win = Win.NONE
				cursor = Vector2i(0, 0)
				_show_room_top_left()
				_refresh()
				queue_redraw()
			elif row == 2:
				test_requested.emit(data.duplicate(true))
			elif row == 4:
				choose_mode = false
				data = level_library.empty_level()
				stage_exists = false
				render_room()
				_show_room_top_left()
				_show_window(Win.TOP)
		Win.EDITOR:
			if row == 1:
				confirm_saving = true
				_show_window(Win.CONFIRM)
			elif row == 2:
				confirm_saving = false
				_show_window(Win.CONFIRM)
			elif row == 4:
				win = Win.NONE
				_refresh()
				queue_redraw()
		Win.CONFIRM:
			if row == 2:
				if confirm_saving:
					_do_save()
				else:
					_do_discard()
			elif row == 3:
				_show_window(Win.EDITOR)
		Win.SAVED:
			if row == 2:
				_show_window(Win.STAGE)
		Win.TEST:
			pass
	input_lock = OPEN_LOCK_SECONDS * 0.5

func _enter_stage(number:int, as_new:bool) -> void:
	stage_number = clampi(number, 1, MAX_STAGE_NUMBER)
	var loaded:Dictionary = level_library.load_level_any(stage_number)
	stage_exists = not loaded.is_empty() and not as_new
	if loaded.is_empty():
		data = level_library.empty_level()
		stage_exists = false
	else:
		data = loaded
	render_room()
	_show_room_top_left()
	_show_window(Win.STAGE)

func _change_number(step:int) -> void:
	# Wrap around: passing 1 jumps to the highest existing number and
	# passing the highest jumps back to 1.
	var highest:int = level_library.next_free_number() - 1
	if highest < 1:
		highest = 1
	stage_number += step
	if stage_number > highest:
		stage_number = 1
	elif stage_number < 1:
		stage_number = highest
	var loaded:Dictionary = level_library.load_level_any(stage_number)
	if loaded.is_empty():
		data = level_library.empty_level()
		stage_exists = false
	else:
		data = loaded
		stage_exists = true
	render_room()
	_show_window(Win.STAGE)

func _do_save() -> void:
	level_library.save_level(stage_number, data)
	level_library.refresh()
	stage_exists = true
	_show_window(Win.SAVED)

func _do_discard() -> void:
	if stage_exists:
		data = level_library.load_level_any(stage_number)
		render_room()
		_show_window(Win.STAGE)
	else:
		choose_mode = false
		data = level_library.empty_level()
		render_room()
		_show_room_top_left()
		_show_window(Win.TOP)

# ------------------------------------------------------------- edit mode

func _process_edit(delta:float) -> void:
	if Input.is_action_just_pressed("pause_game"):
		_show_window(Win.EDITOR)
		input_lock = OPEN_LOCK_SECONDS
		return
	if Input.is_action_just_pressed("select"):
		win = Win.PICKER
		input_lock = OPEN_LOCK_SECONDS
		_refresh()
		return
	var moved:bool = false
	var step:Vector2i = Vector2i.ZERO
	if _held("left"):
		step.x = -1
	elif _held("right"):
		step.x = 1
	if _held("up"):
		step.y = -1
	elif _held("down"):
		step.y = 1
	if step != Vector2i.ZERO:
		if repeat_timer <= 0.0:
			var next:Vector2i = cursor + step
			next.x = clampi(next.x, 0, int(data.width) - 1)
			next.y = clampi(next.y, 0, int(data.height) - 1)
			if next != cursor:
				cursor = next
				moved = true
				update_editor_camera()
			repeat_timer = REPEAT_RATE if repeat_active else REPEAT_DELAY
			repeat_active = true
		repeat_timer -= delta
	else:
		repeat_timer = 0.0
		repeat_active = false
	if Input.is_action_just_pressed("shoot_left"):
		_paint(cursor)
	elif Input.is_action_pressed("shoot_right"):
		brush_on = true
		if moved or last_painted != cursor:
			_paint(cursor)
	else:
		brush_on = false
		last_painted = Vector2i(-1, -1)
	if moved or Input.is_action_just_pressed("shoot_left") or brush_on:
		queue_redraw()

func _paint(cell:Vector2i) -> void:
	var value:int = PALETTE[tile_index]
	var rows_array:Array = data["tiles"]
	rows_array[cell.y][cell.x] = value
	last_painted = cell
	render_room()

func _process_picker() -> void:
	if Input.is_action_just_pressed("select") or Input.is_action_just_pressed("pause_game"):
		win = Win.NONE
		input_lock = OPEN_LOCK_SECONDS
		_refresh()
		return
	if _pressed("left"):
		tile_index = (tile_index + PALETTE.size() - 1) % PALETTE.size()
		queue_redraw()
	elif _pressed("right"):
		tile_index = (tile_index + 1) % PALETTE.size()
		queue_redraw()

func _process_test() -> void:
	if _pressed("up"):
		selection = (selection + selectable.size() - 1) % selectable.size()
		_refresh()
	elif _pressed("down"):
		selection = (selection + 1) % selectable.size()
		_refresh()
	elif _accept_pressed():
		var row:int = selectable[selection]
		if row == 0:
			G.GAME.gameplay_active = true
			hide()
		elif row == 2:
			test_exited.emit()
		input_lock = OPEN_LOCK_SECONDS

# The game asks for this window when START is pressed during a test run.
func open_test_window() -> void:
	G.GAME.gameplay_active = false
	_show_window(Win.TEST)
	show()
	input_lock = OPEN_LOCK_SECONDS

# ------------------------------------------------------------------ draw

func _draw() -> void:
	if win == Win.NONE:
		_draw_grid()
		_draw_cursor()
		return
	if win == Win.PICKER:
		_draw_picker()
		return
	_draw_panel(Rect2(Vector2.ZERO, size), PANEL_H)
	# Labels sit over the panel like the options window's rows.
	var panel:Rect2 = _panel_rect(PANEL_H)
	var row_h:float = (panel.size.y - 2.0 * LETTER) / ROW_SLOTS
	for index:int in ROW_SLOTS:
		row_labels[index].position = panel.position + Vector2(LETTER, LETTER + row_h * (index + 0.5) - LETTER / 2.0)
		row_labels[index].size = Vector2(maxf(panel.size.x - 2.0 * LETTER, 1.0), LETTER)
	hint_label.position = panel.position + Vector2(LETTER, panel.size.y - 2.0 * LETTER - 2.0)
	hint_label.size = Vector2(maxf(panel.size.x - 2.0 * LETTER, 1.0), 2.0 * LETTER)

func _panel_rect(height:float) -> Rect2:
	return Rect2(size.x * (0.5 - WIDTH_RATIO / 2.0), size.y * 0.5 - height * 0.5, size.x * WIDTH_RATIO, height)

func _draw_panel(_full:Rect2, height:float) -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, _panel_rect(height))

func _draw_grid() -> void:
	var cam = G.CAM
	var origin:Vector2 = Vector2(cam.position)
	var top_left:Vector2 = -origin
	var cell:float = G.Box_W
	var first_x:int = floori(top_left.x / cell)
	var first_y:int = floori(top_left.y / cell)
	for column:int in range(first_x, first_x + 22):
		var x:float = column * cell + origin.x
		if x < 0.0 or x > size.x:
			continue
		draw_rect(Rect2(x, 0.0, 1.0, size.y), GRID_COLOR, true)
	for row:int in range(first_y, first_y + 13):
		var y:float = row * cell + origin.y
		if y < 0.0 or y > size.y:
			continue
		draw_rect(Rect2(0.0, y, size.x, 1.0), GRID_COLOR, true)

func _draw_cursor() -> void:
	if Time.get_ticks_msec() % CURSOR_BLINK_MSEC >= CURSOR_BLINK_MSEC * 5 / 8:
		return
	var cam = G.CAM
	var top_left:Vector2 = Vector2((cursor.x + 1) * G.Box_W, (cursor.y + 1) * G.Box_W) + Vector2(cam.position)
	var rect:Rect2 = Rect2(top_left, Vector2(G.Box_W, G.Box_W))
	_draw_outline(rect, 2.0, Color.WHITE)

func _draw_outline(rect:Rect2, width:float, color:Color) -> void:
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - width), Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, width), Vector2(width, rect.size.y - 2.0 * width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x - width, width), Vector2(width, rect.size.y - 2.0 * width)), color, true)

func _draw_picker() -> void:
	var icon:float = G.Box_W
	var gap:float = 4.0
	var width:float = PALETTE.size() * (icon + gap) - gap
	var height:float = icon + 2.0 * LETTER
	var panel:Rect2 = Rect2((size.x - width) * 0.5 - LETTER, (size.y - height) * 0.5, width + 2.0 * LETTER, height)
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, panel)
	var tile_set:TileSet = G.GAME.Stage_TILES.tile_set
	var source:TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
	var y:float = panel.position.y + LETTER
	for index:int in PALETTE.size():
		var x:float = panel.position.x + LETTER + index * (icon + gap)
		var rect:Rect2 = Rect2(x, y, icon, icon)
		var value:int = PALETTE[index]
		if value != G.EMPTY_CELL and source != null:
			draw_texture_rect_region(source.texture, rect, source.get_tile_texture_region(Vector2i(value, 0)))
		else:
			draw_rect(rect, Color(0.08, 0.08, 0.08), true)
		if index == tile_index:
			var blink:bool = Time.get_ticks_msec() % CURSOR_BLINK_MSEC < CURSOR_BLINK_MSEC * 5 / 8
			if blink:
				_draw_outline(rect, 2.0, Color.WHITE)
