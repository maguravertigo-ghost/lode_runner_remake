## Pause screen of the metroidvania mode: the tab bar on top (INFO / MAP /
## SETTINGS) is switched with the shot buttons, START gets back into the
## game. The tab the player left stays selected, so a quick peek at the map
## never costs two switches.
##
##   INFO     what the hero carries: gold, crystals, how much of the world
##            map is open
##   MAP      the world map itself (see WorldMapView_class)
##   SETTINGS the options overlay plus the hard exit: the world keeps only
##            what was written at a save point, so leaving here drops
##            everything gathered since the last save room.
class_name WorldPauseMenu_class
extends Control

signal resume_requested
signal options_requested
signal exit_requested

const TAB_INFO:int = 0
const TAB_MAP:int = 1
const TAB_SETTINGS:int = 2
const TABS:Array[String] = ["INFO", "MAP", "SETTINGS"]
const SETTINGS_LABELS:Array[String] = ["OPTIONS", "EXIT TO MENU"]
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const HINT_TEXT:String = "shots: tab   select: apply   start: resume"
const OPEN_LOCK_SECONDS:float = 0.2

var tab_index:int = TAB_INFO
var settings_index:int = 0
var input_lock:float = 0.0
var tab_labels:Array[PixelFont] = []
var info_lines:Array[PixelFont] = []
var settings_items:Array[PixelFont] = []
var hint:PixelFont
var map_legend:PixelFont
var map_view:WorldMapView_class
var world:WorldState_class = null
var map_rooms:Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4093

	for index:int in TABS.size():
		var tab:PixelFont = _make_label("Tab" + str(index))
		tab.anchor_left = float(index) / float(TABS.size())
		tab.anchor_right = float(index + 1) / float(TABS.size())
		tab.anchor_top = 0.0
		tab.anchor_bottom = 0.0
		tab.offset_left = 0.0
		tab.offset_right = 0.0
		tab.offset_top = 2.0
		tab.offset_bottom = 14.0
		tab_labels.append(tab)

	for index:int in 5:
		var line:PixelFont = _make_label("InfoLine" + str(index))
		line.offset_top = 34.0 + float(index) * 13.0
		line.offset_bottom = line.offset_top + 12.0
		info_lines.append(line)

	for index:int in SETTINGS_LABELS.size():
		var item:PixelFont = _make_label("Setting" + str(index))
		item.offset_top = 70.0 + float(index) * 14.0
		item.offset_bottom = item.offset_top + 13.0
		settings_items.append(item)

	map_view = WorldMapView_class.new()
	map_view.name = "WorldMap"
	add_child(map_view)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	map_legend = _make_label("MapLegend")
	map_legend.offset_top = 152.0
	map_legend.offset_bottom = 164.0

	hint = _make_label("HintLine")
	hint.offset_top = 164.0
	hint.offset_bottom = 174.0
	hint.set_text(HINT_TEXT, Color(0.7, 0.7, 0.7))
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
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 0.0
	label.offset_bottom = 12.0
	return label

func open(state:WorldState_class, rooms:Array) -> void:
	world = state
	map_rooms = rooms
	settings_index = 0
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	show()

func close() -> void:
	hide()

func _switch_tab(step:int) -> void:
	tab_index = posmod(tab_index + step, TABS.size())
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(hint):
		return
	for index:int in tab_labels.size():
		tab_labels[index].set_text(TABS[index], Color.WHITE if index == tab_index else ITEM_COLOR)
	for index:int in info_lines.size():
		info_lines[index].set_text(_info_line(index), Color(0.9, 0.9, 0.9))
		info_lines[index].visible = tab_index == TAB_INFO
	for index:int in settings_items.size():
		settings_items[index].set_text(SETTINGS_LABELS[index], Color.WHITE if index == settings_index else ITEM_COLOR)
		settings_items[index].visible = tab_index == TAB_SETTINGS
	map_view.visible = tab_index == TAB_MAP
	map_legend.visible = tab_index == TAB_MAP
	if tab_index == TAB_MAP:
		map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		map_view.refresh(map_rooms, world, false)
		map_legend.set_text("GREY ROOM   YELLOW SAVE   GAP EXIT", Color(0.7, 0.7, 0.7))

func _info_line(index:int) -> String:
	if world == null:
		return ""
	match index:
		0:
			return "ROOM   " + WorldState_class.short_room(world.room)
		1:
			return "GOLD   %d / %d" % [world.hero_gold, world.total_gold]
		2:
			return "CRYSTALS   BLUE %d   RED %d" % [world.crystal_count("blue"), world.crystal_count("red")]
		3:
			return "MAP   %d%%" % world.map_percent()
		4:
			return "PROGRESS IS SAVED AT SAVE POINTS"
	return ""

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	# START is the way back into the room - never a menu action here.
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_cancel"):
		resume_requested.emit()
		return
	if Input.is_action_just_pressed("shoot_left"):
		_switch_tab(-1)
		return
	if Input.is_action_just_pressed("shoot_right"):
		_switch_tab(1)
		return
	if tab_index != TAB_SETTINGS:
		return
	if Input.is_action_just_pressed("up") or Input.is_action_just_pressed("ui_up"):
		settings_index = posmod(settings_index - 1, SETTINGS_LABELS.size())
		_refresh()
	elif Input.is_action_just_pressed("down") or Input.is_action_just_pressed("ui_down"):
		settings_index = posmod(settings_index + 1, SETTINGS_LABELS.size())
		_refresh()
	elif Input.is_action_just_pressed("select") or Input.is_action_just_pressed("ui_accept"):
		if settings_index == 0:
			options_requested.emit()
		else:
			exit_requested.emit()
