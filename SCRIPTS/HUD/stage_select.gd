## Interactive stage select (NES Tanks style): the stage intro stays on
## screen; up/down choose the level, START begins the game. No auto-launch.
class_name StageSelectScreen_class
extends Control

signal change_requested(step:int)
signal start_requested
# Secret item: SELECT on this screen opens the level editor.
signal editor_requested

var stage_number:int = 1
var score_text:String = ""
var stage_label:PixelFont
var score_label:PixelFont
var hint_label:PixelFont

# Key auto-repeat with a speed ramp: one step per tap, and while the key is
# held the steps repeat faster and faster until a reasonable top speed.
const REPEAT_DELAY:float = 0.35    # hold time before the first auto step
const REPEAT_START:float = 0.22    # first auto-repeat interval
const REPEAT_MIN:float = 0.06      # fastest interval once the ramp is full
const REPEAT_RAMP:float = 1.2      # seconds of holding to reach the fastest
var hold_time:float = 0.0
var repeat_timer:float = 0.0

func setup(p_stage:int, p_score_text:String) -> void:
	stage_number = p_stage
	score_text = p_score_text
	if is_node_ready():
		_refresh()

func set_stage(p_stage:int) -> void:
	stage_number = p_stage
	if is_node_ready():
		_refresh()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4080

	stage_label = PixelFont.new()
	stage_label.char_size = Vector2(10, 10)
	stage_label.spacing = -1
	stage_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_label)
	stage_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Same bottom score block/margins as every other overlay.
	score_label = G.GAME.make_score_footer()
	add_child(score_label)

	# Small navigation hints at the top right, right-aligned, quiet grey.
	hint_label = PixelFont.new()
	hint_label.char_size = Vector2(10, 10)
	hint_label.spacing = 0
	hint_label.line_spacing = 2
	hint_label.horizontal_alignment = 1
	hint_label.vertical_alignment = -1
	hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint_label.offset_left = 0.0
	hint_label.offset_right = -10.0
	hint_label.offset_top = 10.0
	hint_label.offset_bottom = 46.0
	hint_label.set_text("up/down - change level\nhold up/down - speed up\nstart - begin game", Color(0.8, 0.8, 0.8))

	_refresh()

func _refresh() -> void:
	stage_label.set_text("STAGE %d START" % stage_number, Color.WHITE)
	score_label.set_text(score_text, Color.WHITE)

func _process(delta:float) -> void:
	if not visible:
		return
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		start_requested.emit()
		return
	if Input.is_action_just_pressed("select"):
		editor_requested.emit()
		return
	var up_held:bool = Input.is_action_pressed("up") or Input.is_action_pressed("ui_up")
	var down_held:bool = Input.is_action_pressed("down") or Input.is_action_pressed("ui_down")
	if up_held == down_held:
		# Neither key, or both at once: nothing happens and the ramp resets.
		# With both held the next single key waits the full delay again.
		hold_time = 0.0
		repeat_timer = REPEAT_DELAY if up_held else 0.0
		return
	var direction:int = 1 if up_held else -1
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up") \
	or Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		# A fresh press steps once at once; holding starts the ramp.
		change_requested.emit(direction)
		hold_time = 0.0
		repeat_timer = REPEAT_DELAY
		return
	hold_time += delta
	repeat_timer -= delta
	if repeat_timer <= 0.0:
		change_requested.emit(direction)
		repeat_timer = lerpf(REPEAT_START, REPEAT_MIN, clampf(hold_time / REPEAT_RAMP, 0.0, 1.0))
