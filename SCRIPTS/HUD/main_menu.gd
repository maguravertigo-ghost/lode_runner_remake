## Main menu overlay: logo in the top third of the game window and a
## centered menu block in the lower two thirds. Built entirely in code,
## added as an overlay of the single game scene.
class_name MainMenu_class
extends Control

signal start_requested
signal options_requested
signal editor_requested
signal world_requested

const LOGO_TEXTURE:Texture2D = preload("res://ASSETS/LOGO/LOGO.png")
const ITEM_LABELS:Array[String] = ["START GAME", "LODE RUNNER WORLD", "EDITOR MODE", "OPTIONS"]
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)

var menu_items:Array[PixelFont] = []
var hiscore_label:PixelFont
var selection:int = 0
# Locks out menu input right after the options overlay closes, so the
# same START press cannot confirm a menu item in the same frame.
var input_lock:float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4090

	# Logo: horizontally centered, vertically centered inside the top
	# third of the window so it never touches the screen edge.
	var logo:TextureRect = TextureRect.new()
	logo.texture = LOGO_TEXTURE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.stretch_mode = TextureRect.STRETCH_KEEP
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	logo.anchor_top = 1.0 / 6.0
	logo.anchor_bottom = 1.0 / 6.0
	logo.offset_left = -LOGO_TEXTURE.get_width() / 2.0
	logo.offset_right = LOGO_TEXTURE.get_width() / 2.0
	logo.offset_top = -LOGO_TEXTURE.get_height() / 2.0
	logo.offset_bottom = LOGO_TEXTURE.get_height() / 2.0

	# Small credit line right under the logo's Broderbund line.
	var credit:PixelFont = PixelFont.new()
	credit.name = "CreditLine"
	credit.char_size = Vector2(10, 10)
	credit.spacing = 0
	credit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(credit)
	credit.anchor_left = 0.5
	credit.anchor_right = 0.5
	credit.anchor_top = 1.0 / 6.0
	credit.anchor_bottom = 1.0 / 6.0
	credit.offset_left = -LOGO_TEXTURE.get_width() / 2.0
	credit.offset_right = LOGO_TEXTURE.get_width() / 2.0
	credit.offset_top = LOGO_TEXTURE.get_height() / 2.0 + 10.0
	credit.offset_bottom = LOGO_TEXTURE.get_height() / 2.0 + 20.0
	credit.set_text("remake made by segurakaa", Color("CC6600"))

	# Menu block: centered on X, its center on the 2/3 height line
	# (the middle of the lower two thirds, just below the logo).
	var block:VBoxContainer = VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(block)
	block.anchor_left = 0.5
	block.anchor_right = 0.5
	block.anchor_top = 2.0 / 3.0
	block.anchor_bottom = 2.0 / 3.0
	block.offset_left = -120.0
	block.offset_right = 120.0
	block.offset_top = -24.0
	block.offset_bottom = 24.0

	for label:String in ITEM_LABELS:
		var item:PixelFont = PixelFont.new()
		item.char_size = Vector2(10, 10)
		item.spacing = -1
		item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.custom_minimum_size = Vector2(240, 10)
		block.add_child(item)
		menu_items.append(item)

	# The record sits near the bottom edge, below the menu items, one
	# full text line lower than the block baseline.
	hiscore_label = PixelFont.new()
	hiscore_label.char_size = Vector2(10, 10)
	hiscore_label.spacing = -1
	hiscore_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hiscore_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hiscore_label)
	hiscore_label.anchor_left = 0.5
	hiscore_label.anchor_right = 0.5
	hiscore_label.anchor_top = 5.0 / 6.0
	hiscore_label.anchor_bottom = 5.0 / 6.0
	hiscore_label.offset_left = -120.0
	hiscore_label.offset_right = 120.0
	hiscore_label.offset_top = 5.0
	hiscore_label.offset_bottom = 15.0
	refresh_hiscore()
	_update_labels()

func refresh_hiscore() -> void:
	if is_instance_valid(hiscore_label):
		hiscore_label.set_text("HI-SCORE " + Game_class.score_text(G.GAME.HI_SCORE), Color.WHITE)

func _update_labels() -> void:
	for index:int in menu_items.size():
		menu_items[index].set_text(ITEM_LABELS[index], Color.WHITE if index == selection else ITEM_COLOR)

func _process(_delta:float) -> void:
	if not visible:
		return
	if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.options_menu) and G.GAME.options_menu.visible:
		return
	if input_lock > 0.0:
		input_lock -= _delta
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		selection = (selection + ITEM_LABELS.size() - 1) % ITEM_LABELS.size()
		_update_labels()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		selection = (selection + 1) % ITEM_LABELS.size()
		_update_labels()
	elif Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
		confirm_selection()

func confirm_selection() -> void:
	match selection:
		0:
			start_requested.emit()
		1:
			world_requested.emit()
		2:
			editor_requested.emit()
		3:
			options_requested.emit()
