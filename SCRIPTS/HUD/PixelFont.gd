## PixelFont – рисует текст из битмап-шрифта (тайлы 8x8 на текстуре 128x48)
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

func _narrow_count(line:String) -> int:
	var count:int = 0
	for ch in line:
		if ch in NARROW_CHARS:
			count += 1
	return count

func _draw() -> void:
	if _text.is_empty() or not font_texture:
		return
	
	var scaled_char_size = char_size * scale_factor
	var scaled_spacing = spacing * scale_factor
	var scaled_line_spacing = line_spacing * scale_factor
	
	var lines = _text.split("\n")
	if lines.is_empty():
		return
	
	var max_line_width = 0
	for line in lines:
		var line_width = line.length() * (scaled_char_size.x + scaled_spacing) - scaled_spacing - _narrow_count(line) * scale_factor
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
		var line_width:float = line.length() * (scaled_char_size.x + scaled_spacing) - scaled_spacing - _narrow_count(line) * scale_factor
		if horizontal_alignment == 0:
			current_x = (control_size.x - line_width) / 2.0
		elif horizontal_alignment == 1:
			current_x = control_size.x - line_width
		for ch in line:
			var idx = _char_map.get(ch, -1)
			var hint:float = -scale_factor if ch in NARROW_CHARS else 0.0
			if idx != -1:
				var rect = _char_rects[idx]
				draw_texture_rect_region(font_texture, Rect2(current_x + hint, current_y, scaled_char_size.x, scaled_char_size.y), rect, _color)
			current_x += scaled_char_size.x + scaled_spacing + hint
		current_y += scaled_char_size.y + scaled_line_spacing
