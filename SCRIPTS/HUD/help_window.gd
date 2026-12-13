## Help overlay: the dark twin of the key setup window. The left column
## lists every rebindable action, the right column shows the key bound to
## it right now. Up/down scroll the list, START returns to the options.
class_name HelpWindow_class
extends Control

signal back_requested

const PANEL_COLOR:Color = Color(0.32, 0.32, 0.32)
const BORDER_COLOR:Color = Color.WHITE
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const HINT_COLOR:Color = Color(0.75, 0.75, 0.75)

const WIDTH_RATIO:float = 0.8
const PANEL_H:float = 152.0
const LETTER:float = 10.0
# Five binding rows per page; the sixth row slot holds the static
# navigation hint instead of scrolling away with the list.
const ROWS_PER_PAGE:int = 5
const NAV_HINT:String = "up/down - scroll   start - back"
const OPEN_LOCK_SECONDS:float = 0.2

var title_label:PixelFont
var name_labels:Array[PixelFont] = []
var key_labels:Array[PixelFont] = []
var hint_label:PixelFont
var selection:int = 0
var input_lock:float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4094
	anchor_left = 0.5 - WIDTH_RATIO / 2.0
	anchor_right = 0.5 + WIDTH_RATIO / 2.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -PANEL_H / 2.0
	offset_bottom = PANEL_H / 2.0
	title_label = _make_label(14.0, 0.0, 1.0, 0)
	for row:int in ROWS_PER_PAGE:
		name_labels.append(_make_label(36.0 + row * 18.0, 0.0, 0.55, -1))
		key_labels.append(_make_label(36.0 + row * 18.0, 0.55, 1.0, 1))
	# The nav hint stays put while the binding rows scroll above it.
	hint_label = PixelFont.new()
	hint_label.char_size = Vector2(10, 10)
	hint_label.spacing = 0
	hint_label.horizontal_alignment = 0
	hint_label.vertical_alignment = -1
	hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint_label.offset_left = 0.0
	hint_label.offset_right = 0.0
	hint_label.offset_top = 36.0 + ROWS_PER_PAGE * 18.0
	hint_label.offset_bottom = 36.0 + ROWS_PER_PAGE * 18.0 + 12.0
	hint_label.set_text(NAV_HINT, Color(0.8, 0.8, 0.8))
	hide()

func _make_label(y:float, from_ratio:float, to_ratio:float, align:int) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.char_size = Vector2(LETTER, LETTER)
	label.spacing = -1
	label.horizontal_alignment = align
	label.vertical_alignment = -1
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.anchor_left = from_ratio
	label.anchor_right = to_ratio
	label.anchor_top = 0.0
	label.anchor_bottom = 0.0
	label.offset_left = LETTER if from_ratio == 0.0 else 0.0
	label.offset_right = -LETTER if to_ratio == 1.0 else 0.0
	label.offset_top = y
	label.offset_bottom = y + LETTER
	return label

func _draw() -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, Rect2(Vector2.ZERO, size))

func open() -> void:
	selection = 0
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	show()

func _refresh() -> void:
	title_label.set_text("CONTROLS", Color.WHITE)
	var scheme:Dictionary = G.key_scheme()
	for row:int in ROWS_PER_PAGE:
		var index:int = selection - selection % ROWS_PER_PAGE + row
		if index >= G.KEY_LABELS.size():
			name_labels[row].set_text("")
			key_labels[row].set_text("")
			continue
		var data:Dictionary = scheme.get(G.KEY_ACTIONS[index], {})
		var color:Color = Color.WHITE if index == selection else ITEM_COLOR
		name_labels[row].set_text(G.KEY_LABELS[index], color)
		key_labels[row].set_text(G.key_display_name(int(data.get("keycode", 0)), int(data.get("location", 0))), color)

func _process(_delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= _delta
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		selection = (selection + G.KEY_LABELS.size() - 1) % G.KEY_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		selection = (selection + 1) % G.KEY_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		back_requested.emit()
