## The window that opens when a gun is found.
##
## It says what was picked up and what it does, in the same pixel font as the
## rest of the game, and it is closed by any key (the OK at the bottom centre
## is a hint, not a cursor target). The room stands still while it is up.
class_name ItemWindow_class
extends Control

signal closed

const BG_COLOR:Color = Color(0.11, 0.11, 0.14, 0.98)
const BORDER_COLOR:Color = Color(0.65, 0.65, 0.70)
const TITLE_COLOR:Color = Color(1.0, 0.93, 0.55)
const ITEM_COLOR:Color = Color(0.95, 0.95, 0.95)
const BODY_COLOR:Color = Color(0.85, 0.85, 0.85)
const DIM_COLOR:Color = Color(0.70, 0.70, 0.72)
const PANEL_WIDTH:float = 296.0
const PANEL_HEIGHT:float = 132.0
const LETTER:float = 12.0
const LINE_H:float = 12.0
# A stray key from the pickup would close the window on the same frame it
# opened: the first moments are quiet.
const OPEN_LOCK_SECONDS:float = 0.30
const MAX_LINE_CHARS:int = 34

var title_label:PixelFont
var item_label:PixelFont
var body_label:PixelFont
var ok_label:PixelFont
var lock:float = 0.0
var is_open:bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Above the level tiles and above the world HUD: the window is the only
	# thing on the screen while it is up.
	z_index = 4096
	z_as_relative = false
	title_label = _make_label("ItemTitle", LINE_H * 2.0)
	item_label = _make_label("ItemName", LINE_H * 3.0)
	body_label = _make_label("ItemBody", LINE_H * 5.0)
	ok_label = _make_label("ItemOk", LINE_H * 5.0)
	hide()

func _make_label(node_name:String, top_padding:float) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func open_item(weapon:String) -> void:
	var panel:Rect2 = _panel_rect()
	title_label.set_text("NEW ITEM ACQUIRED", TITLE_COLOR)
	item_label.set_text(Weapons_class.name_of(weapon), ITEM_COLOR)
	body_label.set_text(_wrap(Weapons_class.describe(weapon)), BODY_COLOR)
	ok_label.set_text("OK", DIM_COLOR)
	_layout(panel)
	lock = OPEN_LOCK_SECONDS
	is_open = true
	show()

func close() -> void:
	if not is_open:
		return
	is_open = false
	hide()
	closed.emit()

func _process(delta:float) -> void:
	if not is_open:
		return
	lock = maxf(lock - delta, 0.0)
	_layout(_panel_rect())

# Any key, any pad button: the window is an acknowledgement, not a menu.
func _input(event:InputEvent) -> void:
	if not is_open or lock > 0.0:
		return
	var pressed:bool = false
	if event is InputEventKey:
		pressed = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventJoypadButton:
		pressed = (event as InputEventJoypadButton).pressed
	if pressed:
		get_viewport().set_input_as_handled()
		close()

func _layout(panel:Rect2) -> void:
	_place(title_label, panel, 8.0)
	_place(item_label, panel, 24.0)
	body_label.position = (panel.position + Vector2(LETTER, 40.0)).round()
	body_label.size = Vector2(panel.size.x - LETTER * 2.0, panel.size.y - 62.0).round()
	ok_label.position = Vector2(panel.position.x, panel.end.y - 24.0).round()
	ok_label.size = Vector2(panel.size.x, LINE_H).round()

func _place(label:PixelFont, panel:Rect2, top:float) -> void:
	label.position = (panel.position + Vector2(LETTER, top)).round()
	label.size = Vector2(panel.size.x - LETTER * 2.0, LINE_H).round()

func _panel_rect() -> Rect2:
	# Whole pixels only: the pixel font and the one pixel border both go soft
	# on a half pixel.
	return Rect2(Vector2(roundf((size.x - PANEL_WIDTH) * 0.5), roundf((size.y - PANEL_HEIGHT) * 0.5)), Vector2(PANEL_WIDTH, PANEL_HEIGHT))

func _draw() -> void:
	if not is_open:
		return
	var panel:Rect2 = _panel_rect()
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BG_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, panel)
	# A thin rule under the title, so the header reads as a header.
	draw_line(Vector2(panel.position.x + LETTER, panel.position.y + 36.0),
		Vector2(panel.end.x - LETTER, panel.position.y + 36.0), BORDER_COLOR, 1.0)

# The font draws one line at a time: the text is broken here, by words.
func _wrap(text:String) -> String:
	var words:Array = text.split(" ", false)
	var lines:Array[String] = []
	var line:String = ""
	for word_value:Variant in words:
		var word:String = str(word_value)
		var candidate:String = word if line == "" else line + " " + word
		if candidate.length() > MAX_LINE_CHARS and line != "":
			lines.append(line)
			line = word
		else:
			line = candidate
	if line != "":
		lines.append(line)
	return "\n".join(lines)
