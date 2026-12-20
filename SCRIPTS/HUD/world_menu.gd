## LODE RUNNER WORLD entry menu: CONTINUE (only when a save exists) and
## NEW GAME. Built like the other overlays - code-made PixelFont lines over
## the game window - and shown from the main menu.
class_name WorldMenu_class
extends Control

signal continue_requested
signal new_game_requested
signal back_requested

const TITLE_TEXT:String = "LODE RUNNER WORLD"
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const HINT_TEXT:String = "up/down - select"
const OPEN_LOCK_SECONDS:float = 0.2

var title:PixelFont
var hint:PixelFont
var items:Array[PixelFont] = []
var labels:Array[String] = []
var block:VBoxContainer
var selection:int = 0
var input_lock:float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4092

	title = _make_label("TitleLine")
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.anchor_top = 0.0
	title.anchor_bottom = 0.0
	title.offset_left = 0.0
	title.offset_right = 0.0
	title.offset_top = 16.0
	title.offset_bottom = 36.0
	title.scale_factor = 1.5
	title.set_text(TITLE_TEXT, Color.WHITE)

	block = VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(block)
	block.anchor_left = 0.5
	block.anchor_right = 0.5
	block.anchor_top = 0.5
	block.anchor_bottom = 0.5
	block.offset_left = -120.0
	block.offset_right = 120.0
	block.offset_top = -16.0
	block.offset_bottom = 16.0

	hint = _make_label("HintLine")
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -26.0
	hint.offset_bottom = -16.0
	hint.set_text(HINT_TEXT, Color(0.8, 0.8, 0.8))
	refresh()
	hide()

func _make_label(node_name:String) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.name = node_name
	label.char_size = Vector2(10, 10)
	label.spacing = -1
	label.horizontal_alignment = 0
	label.vertical_alignment = 0
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

# CONTINUE only exists when the world has a save file; on a fresh install
# NEW GAME is the first and only line.
func refresh() -> void:
	labels = ["NEW GAME"]
	var world_name:String = WorldState_class.DEFAULT_WORLD
	if WorldState_class.has_save_for(world_name):
		labels = ["CONTINUE", "NEW GAME"]
	for item:PixelFont in items:
		if is_instance_valid(item):
			item.queue_free()
	items.clear()
	for label_text:String in labels:
		var item:PixelFont = PixelFont.new()
		item.char_size = Vector2(10, 10)
		item.spacing = -1
		item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.custom_minimum_size = Vector2(240, 10)
		block.add_child(item)
		items.append(item)
	selection = 0
	_refresh_labels()

func open() -> void:
	refresh()
	input_lock = OPEN_LOCK_SECONDS
	show()

func _refresh_labels() -> void:
	for index:int in items.size():
		items[index].set_text(labels[index], Color.WHITE if index == selection else ITEM_COLOR)

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		selection = (selection + labels.size() - 1) % maxi(labels.size(), 1)
		_refresh_labels()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		selection = (selection + 1) % maxi(labels.size(), 1)
		_refresh_labels()
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		confirm_selection()
	elif Input.is_action_just_pressed("ui_cancel"):
		back_requested.emit()

func confirm_selection() -> void:
	var label_text:String = labels[clampi(selection, 0, labels.size() - 1)]
	if label_text == "CONTINUE":
		continue_requested.emit()
	else:
		new_game_requested.emit()
