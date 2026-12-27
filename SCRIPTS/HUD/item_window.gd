## The window that opens when a gun is found.
##
## It says what was picked up and what it does, in the same pixel font as the
## rest of the game, and it is closed by any key (the OK at the bottom centre
## is a hint, not a cursor target). The room stands still while it is up.
##
## Two rules keep the text readable, both learned the hard way: the font sheet
## is a 16x6 grid of TEN pixel cells (PixelFont defaults to 8, which slices the
## atlas wrong and shows another glyph), and every label lands on a whole
## pixel, or the nearest-neighbour filter smears the letters.
class_name ItemWindow_class
extends Control

signal closed

const BG_COLOR:Color = Color(0.11, 0.11, 0.14, 0.98)
const BORDER_COLOR:Color = Color(0.65, 0.65, 0.70)
const TITLE_COLOR:Color = Color(1.0, 0.93, 0.55)
const ITEM_COLOR:Color = Color(0.95, 0.95, 0.95)
const BODY_COLOR:Color = Color(0.85, 0.85, 0.85)
const DIM_COLOR:Color = Color(0.70, 0.70, 0.72)
# The sheet: 10 px cells, a one pixel gap eaten by spacing = -1.
const LETTER:float = 10.0
const LINE_H:float = 14.0
const PANEL_WIDTH:float = 300.0
const PANEL_HEIGHT:float = 164.0
const PAD:float = 12.0
const TITLE_TOP:float = 8.0
const RULE_TOP:float = 28.0
const ITEM_TOP:float = 34.0
const BODY_TOP:float = 54.0
const BODY_LINES:int = 5
const OK_WIDTH:float = 52.0
const OK_HEIGHT:float = 18.0
const OK_BOTTOM:float = 16.0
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
	title_label = _make_label("ItemTitle", 0)
	item_label = _make_label("ItemName", 0)
	body_label = _make_label("ItemBody", -1)
	ok_label = _make_label("ItemOk", 0)
	hide()

func _make_label(node_name:String, align:int) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.name = node_name
	label.char_size = Vector2(LETTER, LETTER)
	label.spacing = -1
	label.horizontal_alignment = align
	label.vertical_alignment = -1
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func open_item(weapon:String) -> void:
	title_label.set_text("NEW ITEM ACQUIRED", TITLE_COLOR)
	item_label.set_text(Weapons_class.name_of(weapon), ITEM_COLOR)
	body_label.set_text(_wrap(Weapons_class.describe(weapon)), BODY_COLOR)
	ok_label.set_text("OK", ITEM_COLOR)
	_layout()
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
	_layout()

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

# Whole pixels everywhere: the panel, every label and the OK button.
func _layout() -> void:
	var panel:Rect2 = panel_rect()
	_place(title_label, panel.position.x + PAD, panel.position.y + TITLE_TOP, panel.size.x - PAD * 2.0)
	_place(item_label, panel.position.x + PAD, panel.position.y + ITEM_TOP, panel.size.x - PAD * 2.0)
	_place(body_label, panel.position.x + PAD, panel.position.y + BODY_TOP, panel.size.x - PAD * 2.0)
	var ok_rect:Rect2 = ok_button_rect(panel)
	_place(ok_label, ok_rect.position.x, ok_rect.position.y + 4.0, ok_rect.size.x)

func _place(label:PixelFont, x:float, y:float, width:float) -> void:
	label.position = Vector2(roundf(x), roundf(y))
	label.size = Vector2(roundf(width), LINE_H * float(BODY_LINES))

func panel_rect() -> Rect2:
	return Rect2(Vector2(roundf((size.x - PANEL_WIDTH) * 0.5), roundf((size.y - PANEL_HEIGHT) * 0.5)),
		Vector2(PANEL_WIDTH, PANEL_HEIGHT))

func ok_button_rect(panel:Rect2) -> Rect2:
	return Rect2(Vector2(roundf(panel.position.x + (panel.size.x - OK_WIDTH) * 0.5),
		roundf(panel.end.y - OK_BOTTOM - OK_HEIGHT)), Vector2(OK_WIDTH, OK_HEIGHT))

func _draw() -> void:
	if not is_open:
		return
	var panel:Rect2 = panel_rect()
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BG_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, panel)
	# A thin rule under the title, so the header reads as a header.
	draw_line(Vector2(panel.position.x + PAD, panel.position.y + RULE_TOP),
		Vector2(panel.end.x - PAD, panel.position.y + RULE_TOP), BORDER_COLOR, 1.0)
	# The OK is a button to look at and any key to press.
	var ok_rect:Rect2 = ok_button_rect(panel)
	var ok_style:StyleBoxFlat = StyleBoxFlat.new()
	ok_style.bg_color = Color(0.20, 0.20, 0.25)
	ok_style.border_color = BORDER_COLOR
	ok_style.set_border_width_all(1)
	ok_style.set_corner_radius_all(4)
	ok_style.anti_aliasing = false
	draw_style_box(ok_style, ok_rect)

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
	# The window is a fixed size: a longer text folds into the last line
	# instead of running over the OK button.
	while lines.size() > BODY_LINES:
		var tail:String = lines.pop_back()
		lines[lines.size() - 1] = lines[lines.size() - 1] + " " + tail
	return "\n".join(lines)
