## GAME OVER overlay: HI-SCORE/SCORE at the top, GAME OVER centered and a
## slowly blinking PRESS START near the bottom. START returns to the menu.
class_name GameOverScreen_class
extends Control

signal start_pressed

const BLINK_SECONDS:float = 0.6
const BLINK_COLORS:Array[Color] = [Color.BLACK, Color.WHITE, Color(0.62, 0.36, 0.16)]

var score:int = 0
var hiscore:int = 0
var beaten:bool = false
var time:float = 0.0
var accepted:bool = false
# PRESS START appears (and START is accepted) only after the GAME_OVER
# melody has played out.
var prompt_ready:bool = false

var hiscore_label:PixelFont
var score_label:PixelFont
var game_over_label:PixelFont
var press_label:PixelFont

func setup(p_score:int, p_hiscore:int, p_beaten:bool) -> void:
	score = p_score
	hiscore = p_hiscore
	beaten = p_beaten
	if is_node_ready():
		_refresh()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4092

	# Top block at the top-third line: HI-SCORE with SCORE directly below.
	var top:VBoxContainer = VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.anchor_top = 1.0 / 6.0
	top.anchor_bottom = 1.0 / 6.0
	top.offset_left = -120.0
	top.offset_right = 120.0
	top.offset_top = -12.0
	top.offset_bottom = 12.0
	hiscore_label = _make_font()
	score_label = _make_font()
	top.add_child(hiscore_label)
	top.add_child(score_label)

	game_over_label = _make_font()
	add_child(game_over_label)
	game_over_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	press_label = _make_font()
	add_child(press_label)
	press_label.anchor_left = 0.5
	press_label.anchor_right = 0.5
	press_label.anchor_top = 5.0 / 6.0
	press_label.anchor_bottom = 5.0 / 6.0
	press_label.offset_left = -120.0
	press_label.offset_right = 120.0
	press_label.offset_top = -5.0
	press_label.offset_bottom = 5.0

	_refresh()
	press_label.hide()

# Unlocks the blinking PRESS START prompt and the START key.
func reveal_prompt() -> void:
	prompt_ready = true
	time = 0.0
	press_label.show()

func _make_font() -> PixelFont:
	var font:PixelFont = PixelFont.new()
	font.char_size = Vector2(10, 10)
	font.spacing = -1
	font.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# One full line height, so stacked labels never overlap.
	font.custom_minimum_size = Vector2(240, 10)
	return font

func _refresh() -> void:
	hiscore_label.set_text("HI-SCORE " + Game_class.score_text(hiscore), Color.WHITE)
	score_label.set_text("SCORE " + Game_class.score_text(score), Color.WHITE)
	game_over_label.set_text("GAME OVER", Color.WHITE)
	press_label.set_text("PRESS START", BLINK_COLORS[0])

func _process(delta:float) -> void:
	time += delta
	# A beaten record makes the hi-score line cycle through the rainbow.
	if beaten:
		hiscore_label.set_text("HI-SCORE " + Game_class.score_text(hiscore), Color.from_hsv(fmod(time * 0.8, 1.0), 0.85, 1.0))
	# PRESS START blinks slowly: black, white, brown.
	if not prompt_ready:
		return
	var blink_index:int = int(time / BLINK_SECONDS) % BLINK_COLORS.size()
	press_label.set_text("PRESS START", BLINK_COLORS[blink_index])

	if accepted:
		return
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		accepted = true
		start_pressed.emit()
