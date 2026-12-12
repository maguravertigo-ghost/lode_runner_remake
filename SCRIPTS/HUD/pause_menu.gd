## Pause menu: the word PAUSE (resume the game) and EXIT (back to the main
## menu). The focus starts on PAUSE; up/down move it, START applies it.
class_name PauseMenu_class
extends Control

signal resume_requested
signal options_requested
signal exit_requested

const ITEM_LABELS:Array[String] = ["PAUSE", "OPTIONS", "EXIT"]
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const OPEN_LOCK_SECONDS:float = 0.2

var items:Array[PixelFont] = []
var selection:int = 0
var input_lock:float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4091

	var block:VBoxContainer = VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(block)
	block.anchor_left = 0.5
	block.anchor_right = 0.5
	block.anchor_top = 0.5
	block.anchor_bottom = 0.5
	block.offset_left = -120.0
	block.offset_right = 120.0
	block.offset_top = -10.0
	block.offset_bottom = 10.0

	for label:String in ITEM_LABELS:
		var item:PixelFont = PixelFont.new()
		item.char_size = Vector2(10, 10)
		item.spacing = -1
		item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.custom_minimum_size = Vector2(240, 10)
		block.add_child(item)
		items.append(item)
	_refresh()
	# The pause menu belongs to the game room only: hidden until opened.
	hide()

func open() -> void:
	selection = 0
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	show()

func _refresh() -> void:
	for index:int in items.size():
		items[index].set_text(ITEM_LABELS[index], Color.WHITE if index == selection else ITEM_COLOR)

func _process(delta:float) -> void:
	if not visible:
		return
	if not get_tree().paused:
		# Never linger over an unpaused game or the menus behind it.
		hide()
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		selection = (selection + ITEM_LABELS.size() - 1) % ITEM_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		selection = (selection + 1) % ITEM_LABELS.size()
		_refresh()
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		if selection == 0:
			resume_requested.emit()
		elif selection == 1:
			options_requested.emit()
		else:
			exit_requested.emit()
