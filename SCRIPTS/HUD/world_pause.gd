## Pause screen of the metroidvania mode.
##
## One dark sheet covers the whole room (dark grey, 85 %), and every tab
## draws on that same background:
##
##   INVENTORY the kit: every gun the hero has found, the one in hand marked.
##             Arrows walk the list, the shot buttons take a gun in hand.
##   INFO      what the hero carries: room, gold, crystals, map percentage
##   MAP       the world map itself (see WorldMapView_class)
##   SETTINGS  OPTIONS, BACK TO EDITOR (a sandbox run only) and always last
##             EXIT TO MAIN MENU
##
## Focus walks between the tab bar and the content: on the tab bar the shot
## buttons switch tabs, inside the content they act on the focused row. That
## is the point - START is the way back into the game and must never be a
## menu button here. OPTIONS therefore opens the familiar options window
## (which does use START for its own rows), EXIT TO MAIN MENU asks first.
class_name WorldPauseMenu_class
extends Control

signal resume_requested
signal options_requested
signal editor_requested
signal exit_requested
signal weapon_chosen(weapon:String)

const TAB_INVENTORY:int = 0
const TAB_INFO:int = 1
const TAB_MAP:int = 2
const TAB_SETTINGS:int = 3
const TABS:Array[String] = ["INVENTORY", "INFO", "MAP", "SETTINGS"]
const INVENTORY_ROWS:int = 6
const OPTIONS_LABEL:String = "OPTIONS"
const EDITOR_LABEL:String = "BACK TO EDITOR"
const EXIT_LABEL:String = "EXIT TO MAIN MENU"
# The room editor plays its rooms in a sandbox: there is an editor to go back
# to, and EXIT stays last in both cases.
const SETTINGS_MAX:int = 3

# Where the input goes: the top tab bar or the open tab.
const FOCUS_TABS:int = 0
const FOCUS_CONTENT:int = 1

# The two answers of the exit question. CONTINUE GAME is the default: a
# lost run must never be one stray press away.
const CONFIRM_LEAVE:int = 0
const CONFIRM_STAY:int = 1
const CONFIRM_LABELS:Array[String] = ["i'm sure", "continue game"]

const BG_COLOR:Color = Color(0.16, 0.16, 0.18, 0.85)
const STRIP_COLOR:Color = Color(0.10, 0.10, 0.12, 0.92)
const LINE_COLOR:Color = Color(0.45, 0.45, 0.50)
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const TEXT_COLOR:Color = Color(0.90, 0.90, 0.90)
const DIM_COLOR:Color = Color(0.70, 0.70, 0.70)
const PANEL_COLOR:Color = Color(0.11, 0.11, 0.13, 0.98)
const OPEN_LOCK_SECONDS:float = 0.2
const STRIP_H:float = 16.0
const INFO_TOP:float = 26.0
const INFO_STEP:float = 13.0
const SETTINGS_TOP:float = 42.0
const SETTINGS_STEP:float = 16.0
const ROW_LEFT:float = 22.0
const MARKER_SIZE:Vector2 = Vector2(6.0, 4.0)

# Filled by open(): a sandbox run gets the BACK TO EDITOR row.
var settings_labels:Array[String] = [OPTIONS_LABEL, EXIT_LABEL]
var tab_index:int = TAB_INFO
var focus:int = FOCUS_TABS
var settings_index:int = 0
var confirm_exit:bool = false
var confirm_index:int = CONFIRM_STAY
var input_lock:float = 0.0

var tab_labels:Array[PixelFont] = []
var inventory_items:Array[PixelFont] = []
var inventory_index:int = 0
var info_lines:Array[PixelFont] = []
var settings_items:Array[PixelFont] = []
var settings_note:PixelFont
var hint:PixelFont
var map_legend:PixelFont
var map_view:WorldMapView_class
var confirm_lines:Array[PixelFont] = []
var confirm_items:Array[PixelFont] = []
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
		tab.offset_top = 3.0
		tab.offset_bottom = 15.0
		tab_labels.append(tab)

	# The inventory shares the row geometry of SETTINGS: same list, other tab.
	for index:int in INVENTORY_ROWS:
		var weapon_row:PixelFont = _make_label("Weapon" + str(index), false)
		weapon_row.offset_left = ROW_LEFT
		weapon_row.offset_top = SETTINGS_TOP + float(index) * SETTINGS_STEP
		weapon_row.offset_bottom = weapon_row.offset_top + 12.0
		inventory_items.append(weapon_row)

	for index:int in 5:
		var line:PixelFont = _make_label("InfoLine" + str(index), false)
		line.offset_left = 12.0
		line.offset_top = INFO_TOP + float(index) * INFO_STEP
		line.offset_bottom = line.offset_top + 12.0
		info_lines.append(line)

	for index:int in SETTINGS_MAX:
		var item:PixelFont = _make_label("Setting" + str(index), false)
		item.offset_left = ROW_LEFT
		item.offset_top = SETTINGS_TOP + float(index) * SETTINGS_STEP
		item.offset_bottom = item.offset_top + 12.0
		settings_items.append(item)

	settings_note = _make_label("SettingsNote", false)
	settings_note.offset_left = 12.0
	settings_note.offset_top = 96.0
	settings_note.offset_bottom = 108.0

	map_view = WorldMapView_class.new()
	map_view.name = "WorldMap"
	add_child(map_view)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.view_area = Rect2(0.0, STRIP_H + 4.0, 320.0, 138.0)

	map_legend = _make_label("MapLegend")
	map_legend.offset_top = 156.0
	map_legend.offset_bottom = 166.0

	for index:int in 2:
		var line:PixelFont = _make_label("ConfirmLine" + str(index))
		line.offset_top = 74.0 + float(index) * 12.0
		line.offset_bottom = line.offset_top + 11.0
		line.scale_factor = 1.0
		confirm_lines.append(line)
	confirm_lines[0].set_text("are you sure you want to exit?", Color.WHITE)
	confirm_lines[1].set_text("all unsaved progress will be lost", DIM_COLOR)

	# The two answers are half-width labels: they stand side by side under
	# the question, the focused one drawn white.
	for index:int in 2:
		var answer:PixelFont = _make_label("ConfirmAnswer" + str(index))
		answer.anchor_left = 0.25 if index == 0 else 0.55
		answer.anchor_right = 0.45 if index == 0 else 0.85
		answer.offset_top = 108.0
		answer.offset_bottom = 120.0
		confirm_items.append(answer)

	hint = _make_label("HintLine")
	hint.offset_top = 168.0
	hint.offset_bottom = 178.0
	hide()

func _make_label(node_name:String, top_wide:bool = true) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.name = node_name
	label.char_size = Vector2(10, 10)
	label.spacing = -1
	label.horizontal_alignment = 0
	label.vertical_alignment = 0
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	if top_wide:
		label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	else:
		label.anchor_left = 0.0
		label.anchor_right = 1.0
		label.offset_right = -8.0
		label.horizontal_alignment = -1
	label.offset_top = 0.0
	label.offset_bottom = 12.0
	return label

func open(state:WorldState_class, rooms:Array) -> void:
	world = state
	map_rooms = rooms
	inventory_index = 0
	if state != null:
		inventory_index = maxi(state.weapons.find(state.weapon), 0)
	settings_labels = [OPTIONS_LABEL, EXIT_LABEL]
	if state != null and state.no_save:
		settings_labels = [OPTIONS_LABEL, EDITOR_LABEL, EXIT_LABEL]
	settings_index = 0
	confirm_exit = false
	confirm_index = CONFIRM_STAY
	focus = FOCUS_TABS
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	show()

func close() -> void:
	hide()

# The game changes what is in hand; the open screen follows at once.
func refresh() -> void:
	_refresh()

func _switch_tab(step:int) -> void:
	tab_index = posmod(tab_index + step, TABS.size())
	settings_index = 0
	inventory_index = 0
	focus = FOCUS_TABS
	_refresh()

# INVENTORY and SETTINGS have rows to act on; INFO and MAP just show.
func _content_has_rows() -> bool:
	return tab_index == TAB_SETTINGS or tab_index == TAB_INVENTORY

func _activate_row() -> void:
	if tab_index == TAB_INVENTORY:
		if world != null and inventory_index >= 0 and inventory_index < world.weapons.size():
			weapon_chosen.emit(world.weapons[inventory_index])
			_refresh()
		return
	if tab_index != TAB_SETTINGS:
		return
	var label:String = settings_labels[clampi(settings_index, 0, settings_labels.size() - 1)]
	if label == OPTIONS_LABEL:
		options_requested.emit()
		return
	if label == EDITOR_LABEL:
		editor_requested.emit()
		return
	confirm_exit = true
	confirm_index = CONFIRM_STAY
	input_lock = OPEN_LOCK_SECONDS
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(hint):
		return
	for index:int in tab_labels.size():
		tab_labels[index].set_text(TABS[index], Color.WHITE if index == tab_index else ITEM_COLOR)
	for index:int in info_lines.size():
		info_lines[index].set_text(_info_line(index), TEXT_COLOR)
		info_lines[index].visible = not confirm_exit and tab_index == TAB_INFO
	for index:int in inventory_items.size():
		var weapon_known:bool = world != null and index < world.weapons.size()
		var weapon_focused:bool = focus == FOCUS_CONTENT and index == inventory_index and tab_index == TAB_INVENTORY
		var weapon_text:String = ""
		if weapon_known:
			weapon_text = Weapons_class.name_of(world.weapons[index])
			if world.weapons[index] == world.weapon:
				weapon_text = weapon_text + "  IN HAND"
		inventory_items[index].set_text(weapon_text, Color.WHITE if weapon_focused else ITEM_COLOR)
		inventory_items[index].visible = weapon_known and not confirm_exit and tab_index == TAB_INVENTORY
	for index:int in settings_items.size():
		var focused:bool = focus == FOCUS_CONTENT and index == settings_index
		var known:bool = index < settings_labels.size()
		settings_items[index].set_text(settings_labels[index] if known else "", Color.WHITE if focused else ITEM_COLOR)
		settings_items[index].visible = known and not confirm_exit and tab_index == TAB_SETTINGS
	settings_note.set_text("progress is kept at save points, not here", DIM_COLOR)
	settings_note.visible = not confirm_exit and tab_index == TAB_SETTINGS
	map_view.visible = not confirm_exit and tab_index == TAB_MAP
	map_legend.visible = not confirm_exit and tab_index == TAB_MAP
	if tab_index == TAB_MAP and not confirm_exit:
		map_view.refresh(map_rooms, world, false)
		map_legend.set_text("grey room   yellow save   gap exit", DIM_COLOR)
	for index:int in confirm_lines.size():
		confirm_lines[index].visible = confirm_exit
	for index:int in confirm_items.size():
		var chosen:bool = index == confirm_index
		confirm_items[index].set_text(CONFIRM_LABELS[index], Color.WHITE if chosen else ITEM_COLOR)
		confirm_items[index].visible = confirm_exit
	hint.set_text(_hint_text(), DIM_COLOR)
	hint.visible = true
	queue_redraw()

func _hint_text() -> String:
	if confirm_exit:
		return "left right choose   space ok   start continue"
	match tab_index:
		TAB_INVENTORY:
			if focus == FOCUS_TABS:
				return "left right tab   down kit   start resume"
			return "up down gun   shots take it   start resume"
		TAB_SETTINGS:
			if focus == FOCUS_TABS:
				return "left right tab   down rows   start resume"
			return "up down row   shots apply   start resume"
		TAB_MAP:
			return "left right tab   start resume"
	return "left right tab   start resume"

func _info_line(index:int) -> String:
	if world == null:
		return ""
	match index:
		0:
			return "room   " + WorldState_class.short_room(world.room).to_lower()
		1:
			return "gold   %d / %d" % [world.hero_gold, world.total_gold]
		2:
			return "crystals   blue %d   red %d" % [world.crystal_count("blue"), world.crystal_count("red")]
		3:
			return "map   %d%%" % world.map_percent()
		4:
			return "gun   " + Weapons_class.name_of(world.weapon).to_lower()
	return ""

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if confirm_exit:
		_process_confirm()
		return
	# START is the way back into the room - never a menu action here.
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_cancel"):
		resume_requested.emit()
		return
	var left:bool = _just("left")
	var right:bool = _just("right")
	var up:bool = _just("up")
	var down:bool = _just("down")
	if focus == FOCUS_TABS:
		if Input.is_action_just_pressed("shoot_left") or left:
			_switch_tab(-1)
		elif Input.is_action_just_pressed("shoot_right") or right:
			_switch_tab(1)
		elif down:
			if _content_has_rows():
				focus = FOCUS_CONTENT
				_refresh()
		return
	# Content: the shot buttons act on the row, arrows walk the rows.
	if up:
		if tab_index == TAB_INVENTORY:
			if inventory_index > 0:
				inventory_index -= 1
				_refresh()
			else:
				focus = FOCUS_TABS
				_refresh()
			return
		if tab_index == TAB_SETTINGS and settings_index > 0:
			settings_index -= 1
			_refresh()
		else:
			focus = FOCUS_TABS
			_refresh()
		return
	if down:
		if tab_index == TAB_INVENTORY:
			var last:int = (world.weapons.size() - 1) if world != null else 0
			if inventory_index < last:
				inventory_index += 1
				_refresh()
			return
		if tab_index == TAB_SETTINGS and settings_index < settings_labels.size() - 1:
			settings_index += 1
			_refresh()
		return
	if Input.is_action_just_pressed("shoot_left") or Input.is_action_just_pressed("shoot_right") or left or right or Input.is_action_just_pressed("select"):
		_activate_row()

func _just(action:String) -> bool:
	return Input.is_action_just_pressed(action) or Input.is_action_just_pressed("ui_" + action)

func _process_confirm() -> void:
	# The last word about a run: left/right pick an answer, SPACE confirms,
	# START means "continue game" - the safe one.
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_cancel"):
		_close_confirm()
		return
	if _just("left") or Input.is_action_just_pressed("shoot_left"):
		confirm_index = CONFIRM_LEAVE
		_refresh()
		return
	if _just("right"):
		confirm_index = CONFIRM_STAY
		_refresh()
		return
	if Input.is_action_just_pressed("shoot_right") or Input.is_action_just_pressed("select"):
		if confirm_index == CONFIRM_STAY:
			_close_confirm()
		else:
			confirm_exit = false
			_refresh()
			exit_requested.emit()

func _close_confirm() -> void:
	confirm_exit = false
	confirm_index = CONFIRM_STAY
	input_lock = OPEN_LOCK_SECONDS * 0.5
	_refresh()

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	# One sheet for every tab: dark grey, 85 %, over the frozen room.
	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR, true)
	draw_rect(Rect2(0.0, 0.0, size.x, STRIP_H), STRIP_COLOR, true)
	draw_rect(Rect2(0.0, STRIP_H, size.x, 1.0), LINE_COLOR, true)
	# The active tab: bright while the tab bar has the focus, dim inside.
	var tab_w:float = size.x / float(TABS.size())
	var marker_color:Color = Color.WHITE if focus == FOCUS_TABS else Color(0.65, 0.65, 0.7)
	var marker_h:float = 2.0 if focus == FOCUS_TABS else 1.0
	draw_rect(Rect2(tab_w * float(tab_index), STRIP_H - marker_h, tab_w, marker_h), marker_color, true)
	if confirm_exit:
		_draw_confirm_panel()
		return
	if focus == FOCUS_CONTENT and tab_index == TAB_SETTINGS:
		var row_y:float = SETTINGS_TOP + float(settings_index) * SETTINGS_STEP + 4.0
		draw_rect(Rect2(10.0, row_y, MARKER_SIZE.x, MARKER_SIZE.y), Color.WHITE, true)
	if focus == FOCUS_CONTENT and tab_index == TAB_INVENTORY:
		var kit_y:float = SETTINGS_TOP + float(inventory_index) * SETTINGS_STEP + 4.0
		draw_rect(Rect2(10.0, kit_y, MARKER_SIZE.x, MARKER_SIZE.y), Color.WHITE, true)

func _draw_confirm_panel() -> void:
	var panel_width:float = minf(size.x - 32.0, 300.0)
	var panel:Rect2 = Rect2(Vector2((size.x - panel_width) * 0.5, 56.0), Vector2(panel_width, 74.0))
	draw_rect(panel, PANEL_COLOR, true)
	draw_rect(panel, Color(0.75, 0.75, 0.8), false, 1.0)
	# The focused answer gets a frame so the choice is obvious.
	var focus_rect:Rect2 = Rect2(size.x * 0.22, 104.0, size.x * 0.24, 20.0) if confirm_index == CONFIRM_LEAVE \
		else Rect2(size.x * 0.50, 104.0, size.x * 0.36, 20.0)
	draw_rect(focus_rect, Color.WHITE, false, 1.0)
