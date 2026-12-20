## In-room HUD of the world mode: room name, collected gold against the
## world total and the crystal inventory on the top two lines, plus the
## save window of the save rooms ("SAVE GAME? YES / NO").
class_name WorldHud_class
extends Control

signal save_confirmed
signal save_cancelled

const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const MESSAGE_SECONDS:float = 1.6

var info:PixelFont
var inventory:PixelFont
var message:PixelFont
var save_question:PixelFont
var save_yes:PixelFont
var save_no:PixelFont
var save_choice:int = 0
var save_open:bool = false
var bar_visible:bool = true
var message_timer:float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4085
	info = _make_label("Info", 2.0, 12.0)
	inventory = _make_label("Inventory", 14.0, 12.0)
	message = _make_label("Message", 96.0, 12.0)
	save_question = _make_label("SaveQuestion", 62.0, 12.0)
	save_yes = _make_half_label("SaveYes", 80.0, 0.0, 0.5)
	save_no = _make_half_label("SaveNo", 80.0, 0.5, 1.0)
	save_question.set_text("SAVE GAME?", Color.WHITE)
	_close_save_nodes()
	message.set_text("", Color.WHITE)

func _make_label(node_name:String, top:float, height:float) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.name = node_name
	label.char_size = Vector2(10, 10)
	label.spacing = -1
	label.horizontal_alignment = 0
	label.vertical_alignment = 0
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + height
	return label

# A label that owns half of the window width: YES / NO stand side by side.
func _make_half_label(node_name:String, top:float, anchor_from:float, anchor_to:float) -> PixelFont:
	var label:PixelFont = _make_label(node_name, top, 12.0)
	label.anchor_left = anchor_from
	label.anchor_right = anchor_to
	label.offset_left = 0.0
	label.offset_right = 0.0
	return label

# The world hides its top bar: room, gold and the map percentage live in
# the pause screen now, and the room itself gets the whole screen. The save
# window and the short messages stay.
func show_bar(shown:bool) -> void:
	bar_visible = shown
	if is_instance_valid(info):
		info.visible = shown
	if is_instance_valid(inventory):
		inventory.visible = shown

func setup(world:WorldState_class) -> void:
	refresh(world, "")

func refresh(world:WorldState_class, room_id:String) -> void:
	if not is_instance_valid(info) or world == null:
		return
	var room_text:String = WorldState_class.short_room(room_id if room_id != "" else world.room)
	info.set_text("%s   GOLD %d/%d   MAP %d%%" % [room_text, world.hero_gold, world.total_gold, world.map_percent()], Color.WHITE)
	inventory.set_text(_inventory_text(world), Color(0.85, 0.85, 0.85))

func _inventory_text(world:WorldState_class) -> String:
	var parts:Array[String] = []
	for colour:String in ["blue", "red"]:
		var count:int = world.crystal_count(colour)
		if count > 0 or world.total_gold > 0:
			parts.append("%s %d" % [colour.to_upper(), count])
	if parts.is_empty():
		return ""
	return "CRYSTALS  " + "   ".join(parts)

# The save point under the hero's feet opens this window; gameplay is
# frozen while it is up, so the hero cannot walk out of it.
func open_save() -> void:
	save_open = true
	save_choice = 0
	show()
	_render_save()

func close_save() -> void:
	save_open = false
	_close_save_nodes()

func is_save_open() -> bool:
	return save_open

func flash_message(text:String) -> void:
	if not is_instance_valid(message):
		return
	message.set_text(text, Color.WHITE)
	message_timer = MESSAGE_SECONDS

func _render_save() -> void:
	save_question.show()
	save_yes.show()
	save_no.show()
	save_yes.set_text("YES", Color.WHITE if save_choice == 0 else ITEM_COLOR)
	save_no.set_text("NO", Color.WHITE if save_choice == 1 else ITEM_COLOR)

func _close_save_nodes() -> void:
	if is_instance_valid(save_question):
		save_question.hide()
	if is_instance_valid(save_yes):
		save_yes.hide()
	if is_instance_valid(save_no):
		save_no.hide()

func _process(delta:float) -> void:
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0 and is_instance_valid(message):
			message.set_text("", Color.WHITE)
	if not save_open:
		return
	if Input.is_action_just_pressed("left") or Input.is_action_just_pressed("right") or Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right"):
		save_choice = 1 - save_choice
		_render_save()
	elif Input.is_action_just_pressed("shoot_left") or Input.is_action_just_pressed("shoot_right") or Input.is_action_just_pressed("ui_accept"):
		# The shot buttons are the metroid confirm; START belongs to the
		# pause screen and must not answer this window.
		save_open = false
		_close_save_nodes()
		if save_choice == 0:
			save_confirmed.emit()
		else:
			save_cancelled.emit()
