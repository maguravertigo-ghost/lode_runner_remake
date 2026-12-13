## PixelFont – рисует текст из битмап-шрифта (ячейки 10x10 на текстуре 160x60)
class_name PixelFont
extends Control

# ------------------------------------------------
# Экспортируемые параметры
# ------------------------------------------------
@export var font_texture: Texture2D
@export var char_size: Vector2 = Vector2(8, 8)
@export var spacing: int = 1
@export var line_spacing: int = 4
@export var default_color: Color = Color.WHITE
@export var scale_factor: float = 1.0
@export var horizontal_alignment: int = 0
@export var vertical_alignment: int = 0

# ------------------------------------------------
# Приватные переменные
# ------------------------------------------------
var _char_rects: Array[Rect2] = []
var _char_map: Dictionary = {}
var _text: String = ""
var _color: Color = Color.WHITE

# ------------------------------------------------
# Инициализация
# ------------------------------------------------
func _ready() -> void:
	font_texture = G.Nes_FONT_SRC as Texture2D
	
	if not font_texture:
		push_error("PixelFont: font_texture не назначена!")
		return
	_build_char_rects()
	_build_char_map()

func _build_char_rects() -> void:
	var cols: int = font_texture.get_width() / char_size.x
	var rows: int = font_texture.get_height() / char_size.y
	_char_rects.clear()
	for row in rows:
		for col in cols:
			_char_rects.append(Rect2(col * char_size.x, row * char_size.y, char_size.x, char_size.y))

func _build_char_map() -> void:
	# Порядок символов должен точно соответствовать текстуре
	var row0 = [" ", "!", '"', "#", "$", "%", "&", "'", "(", ")", "*", "+", ",", "-", ".", "/"]
	var row1 = ["0","1","2","3","4","5","6","7","8","9",":",";","<","=",">","?"]
	var row2 = ["@","A","B","C","D","E","F","G","H","I","J","K","L","M","N","O"]
	var row3 = ["P","Q","R","S","T","U","V","W","X","Y","Z","[","\\","]","^","_"]
	var row4 = ["`","a","b","c","d","e","f","g","h","i","j","k","l","m","n","o"]
	# Row 6 tail per the sheet: cells 12..14 are icons (hero head, gold
	# pile, bot head), the rest are empty - text never addresses them.
	var row5 = ["p","q","r","s","t","u","v","w","x","y","z","{","|","}","~","№"]
	var all_chars = row0 + row1 + row2 + row3 + row4 + row5
	_char_map.clear()
	for idx in all_chars.size():
		_char_map[all_chars[idx]] = idx

func set_text(new_text: String, color: Color = default_color) -> void:
	if _text != new_text or _color != color:
		_text = new_text
		_color = color
		queue_redraw()

# Narrow glyphs get a one-pixel left hint when a line is drawn: the glyph
# itself shifts one pixel left and the next one starts one pixel earlier.
const NARROW_CHARS:String = "1ILTY"

# Hunting for the lowercase half of the sheet. The sheet is a 16x6 grid of
# 10x10 cells (160x60); lowercase letters sit inside their cells with wide
# transparent margins, so a plain 10px advance leaves visible gaps. Rule
# per the sheet measurements: draw the glyph flush against the left edge of
# its pen slot and advance by glyph width + one pixel. The right-side
# offsets (1px a m w x / 2px the rest / 6px i l) map to advances of 8, 7
# and 3 pixels.
const LOWERCASE:String = "abcdefghijklmnopqrstuvwxyz"
const LOWER_ADVANCE:Dictionary = { "a": 8, "m": 8, "w": 8, "x": 8, "i": 3, "l": 3 }
const LOWER_DEFAULT_ADVANCE:float = 7.0
# The sheet draws every lowercase glyph with a 1px left margin, so the pen
# slot shifts the cell 1px left to put the ink flush at the pen.
const LOWER_SHIFT:float = 1.0

func _advance_of(ch:String) -> float:
	if ch in LOWERCASE:
		return float(LOWER_ADVANCE.get(ch, LOWER_DEFAULT_ADVANCE))
	return char_size.x + spacing + (-1.0 if ch in NARROW_CHARS else 0.0)

# Total pen width of a line. The old formula dropped one trailing spacing;
# keep that for non-lowercase lines so existing layouts stay pixel-identical.
func _line_width(line:String, scale:float) -> float:
	if line.is_empty():
		return 0.0
	var width:float = 0.0
	for ch in line:
		width += _advance_of(ch)
	var last:String = line[line.length() - 1]
	if not (last in LOWERCASE):
		width -= spacing
	return width * scale

func _draw() -> void:
	if _text.is_empty() or not font_texture:
		return
	
	var scaled_char_size = char_size * scale_factor
	var scaled_spacing = spacing * scale_factor
	var scaled_line_spacing = line_spacing * scale_factor
	
	var lines = _text.split("\n")
	if lines.is_empty():
		return
	
	var max_line_width:float = 0.0
	for line in lines:
		var line_width:float = _line_width(line, scale_factor)
		if line_width > max_line_width:
			max_line_width = line_width
	var total_height = lines.size() * (scaled_char_size.y + scaled_line_spacing) - scaled_line_spacing
	
	var control_size = size
	var start_x = 0.0
	var start_y = 0.0
	
	match horizontal_alignment:
		-1: start_x = 0.0
		0: start_x = (control_size.x - max_line_width) / 2.0
		1: start_x = control_size.x - max_line_width
	
	match vertical_alignment:
		-1: start_y = 0.0
		0: start_y = (control_size.y - total_height) / 2.0
		1: start_y = control_size.y - total_height
	
	var current_y = start_y
	for line in lines:
		# Center/right-align each line independently, not against the widest
		# line; the lives intermission contains two different line lengths.
		var current_x:float = start_x
		var line_width:float = _line_width(line, scale_factor)
		if horizontal_alignment == 0:
			current_x = (control_size.x - line_width) / 2.0
		elif horizontal_alignment == 1:
			current_x = control_size.x - line_width
		for ch in line:
			var idx = _char_map.get(ch, -1)
			if idx != -1:
				var rect = _char_rects[idx]
				# Lowercase glyphs are drawn flush left in their pen slot.
				var shift:float = 0.0
				if ch in LOWERCASE:
					shift = LOWER_SHIFT * scale_factor
				draw_texture_rect_region(font_texture, Rect2(current_x - shift, current_y, scaled_char_size.x, scaled_char_size.y), rect, _color)
			current_x += _advance_of(ch) * scale_factor
		current_y += scaled_char_size.y + scaled_line_spacing
