## Interactive stage select (NES Tanks style): the stage intro stays on
## screen; up/down choose the level, START begins the game. No auto-launch.
class_name StageSelectScreen_class
extends Control

signal change_requested(step:int)
signal start_requested

var stage_number:int = 1
var score_text:String = ""
var stage_label:PixelFont
var score_label:PixelFont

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

	_refresh()

func _refresh() -> void:
	stage_label.set_text("STAGE %d START" % stage_number, Color.WHITE)
	score_label.set_text(score_text, Color.WHITE)

func _process(_delta:float) -> void:
	if not visible:
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		change_requested.emit(1)
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		change_requested.emit(-1)
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		start_requested.emit()
