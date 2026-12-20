## Options overlay: the window is a grey rounded panel anchored to 80%
## of the game view width, white outline, crisp pixel edges (no
## anti-aliasing). The margin is one letter wide/high. Rows are
## left-aligned labels at the inner margin - MUSIC / SOUNDS /
## FULLSCREEN / CONTROLS / HELP / (empty gap) / BACK - and each slider is ten
## vertically stretched rectangles right-aligned to the inner margin,
## filled white up to the value, empty (dark grey inside, white outline)
## above it. MUSIC starts at 70, SOUNDS at 80, CONTROLS opens the key
## setup clone, HELP opens the bindings list, BACK returns.
class_name OptionsMenu_class
extends Control

signal back_requested
signal controls_requested
signal help_requested

const ROW_LABELS:Array[String] = ["MUSIC", "SOUNDS", "FULLSCREEN", "CONTROLS", "HELP", "BACK"]
# Rows occupy seven slots; BACK sits in the last one, so an empty slot
# above it reads as a visual gap.
const ROW_SLOTS:int = 7
const BACK_SLOT:int = 6
const DEFAULT_MUSIC:int = 70
const DEFAULT_SOUNDS:int = 80
const BLOCKS:int = 10
const BLOCK_STEP:int = 10
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const PANEL_COLOR:Color = Color(0.32, 0.32, 0.32)
const BORDER_COLOR:Color = Color.WHITE
const BLOCK_ON:Color = Color.WHITE
const BLOCK_OFF_FILL:Color = Color(0.22, 0.22, 0.22)
const OPEN_LOCK_SECONDS:float = 0.2

const WIDTH_RATIO:float = 0.8
const PANEL_H:float = 152.0
const LETTER:float = 10.0
const BLOCK_W:float = 8.0
const BLOCK_H:float = 12.0
const BLOCK_GAP:float = 3.0

var music_value:int = DEFAULT_MUSIC
var sounds_value:int = DEFAULT_SOUNDS
var selection:int = 0
var input_lock:float = 0.0
# A modal child (CONTROLS / HELP) floats over this window; its input
# stays quiet until the modal closes.
var modal:bool = false
var labels:Array[PixelFont] = []
var state_label:PixelFont
var hint_label:PixelFont

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4092
	# The window itself: 80% of the view width, centered, fixed height.
	anchor_left = 0.5 - WIDTH_RATIO / 2.0
	anchor_right = 0.5 + WIDTH_RATIO / 2.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -PANEL_H / 2.0
	offset_bottom = PANEL_H / 2.0
	for label_index:int in ROW_LABELS.size():
		var label:PixelFont = PixelFont.new()
		label.char_size = Vector2(LETTER, LETTER)
		label.spacing = -1
		label.horizontal_alignment = -1
		label.vertical_alignment = -1
		label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		labels.append(label)
	# Right-aligned ON/OFF on the FULLSCREEN row, at the sliders' edge.
	state_label = PixelFont.new()
	state_label.char_size = Vector2(LETTER, LETTER)
	state_label.spacing = -1
	state_label.horizontal_alignment = 1
	state_label.vertical_alignment = -1
	state_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(state_label)
	# Small navigation hints at the panel's bottom right, right-aligned
	# inside the frame margin.
	hint_label = PixelFont.new()
	hint_label.char_size = Vector2(10, 10)
	hint_label.spacing = 0
	hint_label.line_spacing = 2
	hint_label.horizontal_alignment = 1
	hint_label.vertical_alignment = 1
	hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint_label.offset_left = 0.0
	hint_label.offset_right = -LETTER
	hint_label.offset_top = 0.0
	hint_label.offset_bottom = -LETTER
	hint_label.set_text("up/down - navigation\nleft/right - change value\nstart - change/accept", Color(0.8, 0.8, 0.8))
	_layout()
	_refresh()
	# Hidden until an OPTIONS item opens it (menu or pause menu).
	hide()

func _notification(what:int) -> void:
	# The resize notification can fire from inside _ready while the panel
	# anchors are still being set - wait until the labels exist.
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout()

func _layout() -> void:
	if state_label == null:
		return
	var row_h:float = (size.y - 2.0 * LETTER) / ROW_SLOTS
	for index:int in labels.size():
		var slot:int = index if index < 5 else BACK_SLOT
		labels[index].position = Vector2(LETTER, LETTER + row_h * (slot + 0.5) - LETTER / 2.0)
		labels[index].size = Vector2(maxf(size.x - 2.0 * LETTER, 1.0), LETTER)
	state_label.position = Vector2(LETTER, LETTER + row_h * 2.5 - LETTER / 2.0)
	state_label.size = Vector2(maxf(size.x - 2.0 * LETTER, 1.0), LETTER)
	queue_redraw()

func open() -> void:
	selection = 0
	input_lock = OPEN_LOCK_SECONDS
	modal = false
	_refresh()
	queue_redraw()
	show()

func _refresh() -> void:
	for index:int in labels.size():
		labels[index].set_text(ROW_LABELS[index], Color.WHITE if index == selection else ITEM_COLOR)
	state_label.set_text("ON" if _is_fullscreen() else "OFF", Color.WHITE if selection == 2 else ITEM_COLOR)

func _is_fullscreen() -> bool:
	var mode:int = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func _draw() -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, Rect2(Vector2.ZERO, size))
	_draw_slider(0, music_value)
	_draw_slider(1, sounds_value)

func _draw_slider(row:int, value:int) -> void:
	var row_h:float = (size.y - 2.0 * LETTER) / ROW_SLOTS
	var total_w:float = BLOCKS * BLOCK_W + (BLOCKS - 1) * BLOCK_GAP
	var x0:float = size.x - LETTER - total_w
	var y:float = LETTER + row_h * (row + 0.5) - BLOCK_H / 2.0
	for index:int in BLOCKS:
		var rect:Rect2 = Rect2(x0 + index * (BLOCK_W + BLOCK_GAP), y, BLOCK_W, BLOCK_H)
		if (index + 1) * BLOCK_STEP <= value:
			draw_rect(rect, BLOCK_ON, true, -1.0, false)
		else:
			draw_rect(rect, BLOCK_OFF_FILL, true, -1.0, false)
			_draw_block_outline(rect)

# One-pixel outline from four filled strips: stays crisp without relying
# on line rasterization at integer edges.
func _draw_block_outline(rect:Rect2) -> void:
	var x1:float = rect.position.x + rect.size.x - 1.0
	var y1:float = rect.position.y + rect.size.y - 1.0
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), BORDER_COLOR, true)
	draw_rect(Rect2(rect.position.x, y1, rect.size.x, 1.0), BORDER_COLOR, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + 1.0, 1.0, rect.size.y - 2.0), BORDER_COLOR, true)
	draw_rect(Rect2(x1, rect.position.y + 1.0, 1.0, rect.size.y - 2.0), BORDER_COLOR, true)

func _process(delta:float) -> void:
	if not visible or modal:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		selection = (selection + ROW_LABELS.size() - 1) % ROW_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		selection = (selection + 1) % ROW_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("left") or Input.is_action_just_pressed("ui_left"):
		if selection == 2:
			_toggle_fullscreen()
		else:
			_adjust(-BLOCK_STEP)
	elif Input.is_action_just_pressed("right") or Input.is_action_just_pressed("ui_right"):
		if selection == 2:
			_toggle_fullscreen()
		else:
			_adjust(BLOCK_STEP)
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		if selection == ROW_LABELS.size() - 1:
			back_requested.emit()
		elif selection == 2:
			_toggle_fullscreen()
		elif selection == 3:
			controls_requested.emit()
		elif selection == 4:
			help_requested.emit()

func _toggle_fullscreen() -> void:
	if is_instance_valid(G.GAME):
		G.GAME.toggle_fullscreen()
	_refresh()

func _adjust(step:int) -> void:
	if selection == 0:
		music_value = clampi(music_value + step, 0, 100)
		if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.music):
			G.GAME.music.set_music_volume(music_value)
		queue_redraw()
	elif selection == 1:
		sounds_value = clampi(sounds_value + step, 0, 100)
		if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.music):
			G.GAME.music.set_sfx_volume(sounds_value)
		queue_redraw()
