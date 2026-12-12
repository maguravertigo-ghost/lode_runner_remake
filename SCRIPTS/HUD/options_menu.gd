## Options overlay: a grey rounded panel with a white outline. The rows
## are left-aligned labels - MUSIC / SOUNDS / CONTROLS / BACK - and the
## sliders sit against the right edge of the inner frame margins. A
## slider is ten vertically stretched rectangles: filled white up to the
## value, empty (dark grey inside, white outline) above it. MUSIC starts
## at 70, SOUNDS at 80, CONTROLS is a placeholder. Up/down pick a row,
## left/right move a slider by ten percent, START on BACK returns.
class_name OptionsMenu_class
extends Control

signal back_requested

const ROW_LABELS:Array[String] = ["MUSIC", "SOUNDS", "CONTROLS", "BACK"]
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

const PANEL_W:float = 360.0
const PANEL_H:float = 132.0
const PAD:float = 20.0
const ROW_H:float = 26.0
const BLOCK_W:float = 11.0
const BLOCK_H:float = 18.0
const BLOCK_GAP:float = 4.0

var music_value:int = DEFAULT_MUSIC
var sounds_value:int = DEFAULT_SOUNDS
var selection:int = 0
var input_lock:float = 0.0
var labels:Array[PixelFont] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4092
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -PANEL_W / 2.0
	offset_right = PANEL_W / 2.0
	offset_top = -PANEL_H / 2.0
	offset_bottom = PANEL_H / 2.0
	for index:int in ROW_LABELS.size():
		var label:PixelFont = PixelFont.new()
		label.char_size = Vector2(10, 10)
		label.spacing = -1
		label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(PAD, PAD + index * ROW_H + (ROW_H - 10.0) / 2.0)
		label.size = Vector2(180.0, 10.0)
		add_child(label)
		labels.append(label)
	_refresh()
	# Hidden until an OPTIONS item opens it (menu or pause menu).
	hide()

func open() -> void:
	selection = 0
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	queue_redraw()
	show()

func _refresh() -> void:
	for index:int in labels.size():
		labels[index].set_text(ROW_LABELS[index], Color.WHITE if index == selection else ITEM_COLOR)

func _draw() -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	draw_style_box(style, Rect2(Vector2.ZERO, Vector2(PANEL_W, PANEL_H)))
	_draw_slider(0, music_value)
	_draw_slider(1, sounds_value)

func _draw_slider(row:int, value:int) -> void:
	var total_w:float = BLOCKS * BLOCK_W + (BLOCKS - 1) * BLOCK_GAP
	var x0:float = PANEL_W - PAD - total_w
	var y:float = PAD + row * ROW_H + (ROW_H - BLOCK_H) / 2.0
	for index:int in BLOCKS:
		var rect:Rect2 = Rect2(x0 + index * (BLOCK_W + BLOCK_GAP), y, BLOCK_W, BLOCK_H)
		if (index + 1) * BLOCK_STEP <= value:
			draw_rect(rect, BLOCK_ON, true)
		else:
			draw_rect(rect, BLOCK_OFF_FILL, true)
			draw_rect(rect, BORDER_COLOR, false, 1.0)

func _process(delta:float) -> void:
	if not visible:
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
		_adjust(-BLOCK_STEP)
	elif Input.is_action_just_pressed("right") or Input.is_action_just_pressed("ui_right"):
		_adjust(BLOCK_STEP)
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		if selection == ROW_LABELS.size() - 1:
			back_requested.emit()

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
