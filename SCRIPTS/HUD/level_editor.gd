## Secret level editor: a full-viewport room view with an options-style
## window stack. The windows follow the agreed flow:
##   TOP      NEW STAGE / CHOOSE STAGE / (gap) / BACK
##   STAGE    STAGE n / EDIT STAGE / TEST STAGE / (gap) / BACK
##   EDITOR   STAGE n EDITOR / SAVE STAGE / DISCARD CHANGES / (gap) / BACK
##   CONFIRM  CONFIRM SAVING or CONFIRM DISCARD / (gap) / YES / NO
##            (existing stages hint "stage n exists / saving will rewrite
##            data" or "stage will / remains unchanged" at the bottom)
##   SAVED    STAGE SAVED / (gap) / BACK
##   TEST     CONTINUE / (gap) / BACK   (pops up over a running test)
## With no window open the editor draws a faint 1px grid and a blinking
## square cursor. Arrows move the cursor and the camera follows it like
## the hero does; shoot-left places one tile, shoot-right is a held pen
## that draws a line, SELECT opens the tile picker (again to close).
## NEW STAGE auto-numbers the level; levels are saved to user://levels/
## as v3 files that override the bundled map of the same number.
##
## WORLD EDITOR (the first row of the TOP window) opens the world map: the
## rooms of the world as tiles, a cursor over the grid and a per-cell window
## (EDIT / TEST / SET START, NEW on an empty cell). A world room is edited
## with the same grid, tiles and picker; Y toggles the brighter screen grid
## (one screen is 20x11 cells) so a room is authored to the map size.
class_name LevelEditor_class
extends Control

signal closed
signal test_requested(data:Dictionary)
signal test_resumed
signal test_exited
signal world_test_requested(room_id:String)

enum Win { NONE, TOP, STAGE, EDITOR, CONFIRM, SAVED, PICKER, TEST, WORLD_MAP, ROOM }

const LETTER:float = 10.0
const WIDTH_RATIO:float = 0.8
const ROW_SLOTS:int = 5
# Rows sit tight: a 10 px letter and a 6 px gap between the items, so a
# five-row window reads as one block instead of a spread column.
const ROW_TOP:float = 8.0
const ROW_PITCH:float = 16.0
# Panel height follows the rows: top margin, the rows, a gap, then the two
# lines of the hint at the bottom. Written out as a number: a constant is
# evaluated at compile time and must not call anything.
#   8 + 4 * 16 + 10 + 4 + 2 * 10 + 4 = 110
const PANEL_H:float = 110.0
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const PANEL_COLOR:Color = Color(0.32, 0.32, 0.32)
const BORDER_COLOR:Color = Color.WHITE
const HINT_COLOR:Color = Color(0.8, 0.8, 0.8)
const GRID_COLOR:Color = Color(0.28, 0.28, 0.28, 0.5)
const SCREEN_GRID_COLOR:Color = Color(0.55, 0.7, 1.0, 0.65)
# Doorways are data, not tiles: the editor paints them so the author can see
# where the room actually lets the hero out.
const EXIT_COLOR:Color = Color(1.0, 0.62, 0.15, 0.9)
const OPEN_LOCK_SECONDS:float = 0.2
const CURSOR_BLINK_MSEC:int = 800
const REPEAT_DELAY:float = 0.3
const REPEAT_RATE:float = 0.1
const MAX_STAGE_NUMBER:int = 9999
# Stage-number ramp: hold left/right to flip faster (same curve as the
# level select screen: 0.35s first repeat, then 0.22 down to 0.06).
const NUM_REPEAT_DELAY:float = 0.35
const NUM_REPEAT_START:float = 0.22
const NUM_REPEAT_MIN:float = 0.06
const NUM_REPEAT_RAMP:float = 1.2

# Slot 0 is the eraser; the rest are the .lvl tile values (no TRAP - it
# is runtime state, never level data).
const PALETTE:Array = [-1, 1, 2, 3, 4, 5, 6, 7, 8, 9]
# After the tiles come the doorway brushes - one per direction - and the
# door eraser. A door is data (cell, side, target room, entry cell), not a
# tile. The slot numbers are written out: a constant is folded at compile
# time and cannot call Array.size().
#   slots 0..9   tiles (PALETTE)
#   slot  10     door east
#   slot  11     door west
#   slot  12     door south
#   slot  13     door north
#   slot  14     door eraser
const DOOR_SLOTS:Array[String] = ["east", "west", "south", "north"]
const DOOR_SLOT:int = 10
const DOOR_ERASE_SLOT:int = 14
# A save point is an object, not a tile: the brush puts the checkpoint of
# the room down, and the world map turns that room yellow by itself.
const SAVE_SLOT:int = 15
# Weapon pickups: one slot per gun the hero can find.
const WEAPON_SLOT:int = 16
# The last slot is the special block: a concrete block the beam guns can
# shove. Bright yellow in the palette, yellow tinted concrete in the room.
const SPECIAL_SLOT:int = 20
const PICKER_SLOTS:int = 21
# The palette icon of a special block: the same yellow as in the room.
const SPECIAL_COLOR:Color = Color(1.0, 0.84, 0.20)
# The palette table: at most this many icons per row, and the panel keeps this
# much room free on each side of the viewport.
const PICKER_COLUMNS:int = 8
const PICKER_MARGIN:float = 16.0
const DOOR_COLOR:Color = Color(1.0, 0.62, 0.15)
const DOOR_BAD_COLOR:Color = Color(1.0, 0.25, 0.25)
# A door that has no room behind it yet: laid out, but asleep.
const DOOR_DIM_COLOR:Color = Color(0.55, 0.55, 0.62)
# The save point of the room: the same green checkpoint the game draws.
const SAVE_COLOR:Color = Color(0.35, 1.0, 0.45)

var win:int = Win.NONE
var confirm_saving:bool = true
var selection:int = 0
var rows:Array[String] = []
var selectable:Array[int] = []
var input_lock:float = 0.0
var repeat_timer:float = 0.0
var repeat_active:bool = false
var num_hold_time:float = 0.0
var num_repeat_timer:float = 0.0

var stage_number:int = 1
var stage_exists:bool = false
var choose_mode:bool = false
var data:Dictionary = {}
var cursor:Vector2i = Vector2i(0, 0)
var tile_index:int = 0
var brush_on:bool = false
var last_painted:Vector2i = Vector2i(-1, -1)

# ---- WORLD EDITOR ----
var editing_world:bool = false
var world_name:String = ""
var world_room_id:String = ""
var world_map_rooms:Array = []
var map_cursor:Vector2i = Vector2i.ZERO
var map_view:WorldMapView_class
var screen_grid_on:bool = true
# A written room can still fail to reach the disk; the SAVED window says so
# instead of claiming success.
var save_failed:bool = false

var row_labels:Array[PixelFont] = []
var hint_label:PixelFont
var level_library:LevelLibrary

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4090
	level_library = G.GAME.level_library
	for index:int in ROW_SLOTS:
		var label:PixelFont = PixelFont.new()
		label.char_size = Vector2(LETTER, LETTER)
		label.spacing = -1
		label.horizontal_alignment = -1
		label.vertical_alignment = -1
		label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		row_labels.append(label)
	map_view = WorldMapView_class.new()
	map_view.name = "WorldMapView"
	map_view.auto_zoom = false
	map_view.blink_cursor = true
	map_view.reveal_all = true
	map_view.show_cursor = true
	map_view.view_area = Rect2(0.0, 0.0, 320.0, 150.0)
	add_child(map_view)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.hide()

	hint_label = PixelFont.new()
	hint_label.char_size = Vector2(LETTER, LETTER)
	hint_label.spacing = 0
	hint_label.line_spacing = 2
	hint_label.horizontal_alignment = -1
	hint_label.vertical_alignment = 1
	hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)
	hide()

func open() -> void:
	data = level_library.empty_level()
	stage_number = level_library.next_free_number()
	stage_exists = false
	choose_mode = false
	tile_index = 0
	editing_world = false
	screen_grid_on = true
	if is_instance_valid(map_view):
		map_view.hide()
	_show_window(Win.TOP)
	render_room()
	_show_room_top_left()
	show()
	input_lock = OPEN_LOCK_SECONDS

# The game calls this when a sandbox run leaves back to the editor: the
# page opens straight on the room that was being played.
func open_world_room(room_id:String) -> void:
	editing_world = true
	screen_grid_on = true
	world_name = WorldState_class.DEFAULT_WORLD
	world_room_id = room_id
	tile_index = 0
	_refresh_world_rooms()
	map_cursor = _map_cell_of(room_id)
	if map_cursor.x < 0:
		map_cursor = _start_room_map_cell()
	_clamp_map_cursor()
	map_view.refresh(world_map_rooms, null, true)
	map_view.set_cursor(map_cursor)
	_enter_world_room(room_id)
	show()
	input_lock = OPEN_LOCK_SECONDS

# ------------------------------------------------------------------ room

func render_room() -> void:
	# Classic stages carry a hidden headroom row and a concrete frame; a
	# world room is exactly its rectangle and the whole rect plays.
	G.GAME.visible_top_row = 0 if editing_world else 1
	if editing_world:
		G.GAME.install_world_room_data(data)
		G.GAME.configure_world_room()
	else:
		G.GAME.install_level_data(data)
		G.GAME.configure_room()
	G.CAM.configure_room_bounds()
	G.GAME.Stage_TILES.show()
	G.GAME.level_objects.hide()
	G.GAME.pixel_font.hide()

func _show_room_top_left() -> void:
	G.CAM.position = Vector2(G.CAM.L_bound, G.CAM.T_bound)

# A classic stage is installed one cell right and down (the frame around
# it); a world room starts at its own origin.
func _cell_offset() -> float:
	return 0.0 if editing_world else 1.0

func update_editor_camera() -> void:
	var cam = G.CAM
	var cell_offset:float = _cell_offset()
	var target:Vector2 = Vector2((cursor.x + cell_offset) * G.Box_W + G.Box_W / 2.0, (cursor.y + cell_offset) * G.Box_W + G.Box_W / 2.0)
	var offset_x:float = cam.position.x + target.x - cam.hW
	var offset_y:float = cam.position.y + target.y - cam.hH
	var new_x:float = cam.position.x
	var new_y:float = cam.position.y
	if offset_x > cam.x_Radius:
		new_x = maxf(cam.position.x - (offset_x - cam.x_Radius), cam.R_bound)
	elif offset_x < -cam.x_Radius:
		new_x = minf(cam.position.x + (-cam.x_Radius - offset_x), cam.L_bound)
	if offset_y > cam.y_Radius:
		new_y = maxf(cam.position.y - (offset_y - cam.y_Radius), cam.B_bound)
	elif offset_y < -cam.y_Radius:
		new_y = minf(cam.position.y + (-cam.y_Radius - offset_y), cam.T_bound)
	cam.position.x = new_x
	cam.position.y = new_y

# ---------------------------------------------------------------- windows

func _show_window(which:int) -> void:
	win = which
	selection = 0
	if which != Win.SAVED:
		save_failed = false
	rows.clear()
	selectable.clear()
	if is_instance_valid(map_view):
		map_view.hide()
	match which:
		Win.WORLD_MAP:
			# The map paints itself; no panel and no rows here.
			rows = []
			selectable = []
			map_view.show()
		Win.ROOM:
			var room_id:String = _room_at(map_cursor)
			if room_id == "":
				rows = ["EMPTY CELL", "NEW ROOM", "", "", "BACK"]
				selectable = [1, 4]
			else:
				rows = [WorldState_class.short_room(room_id), "EDIT ROOM", "TEST ROOM", "SET START", "BACK"]
				selectable = [1, 2, 3, 4]
		Win.TOP:
			editing_world = false
			rows = ["WORLD EDITOR", "NEW STAGE", "CHOOSE STAGE", "", "BACK"]
			selectable = [0, 1, 2, 4]
		Win.STAGE:
			rows = ["STAGE %d" % stage_number, "EDIT STAGE", "TEST STAGE", "", "BACK"]
			selectable = [0, 1, 2, 4]
		Win.EDITOR:
			if editing_world:
				rows = [WorldState_class.short_room(world_room_id), "SAVE ROOM", "DISCARD CHANGES", "TIDY DOORS", "BACK"]
				selectable = [1, 2, 3, 4]
			else:
				rows = ["STAGE %d EDITOR" % stage_number, "SAVE STAGE", "DISCARD CHANGES", "", "BACK"]
				selectable = [1, 2, 4]
		Win.CONFIRM:
			rows = ["CONFIRM SAVING" if confirm_saving else "CONFIRM DISCARD", "", "YES", "NO"]
			selectable = [2, 3]
		Win.SAVED:
			if save_failed:
				rows = ["SAVE FAILED", "", "BACK"]
			else:
				rows = [("ROOM SAVED" if editing_world else "STAGE SAVED"), "", "BACK"]
			selectable = [2]
		Win.TEST:
			rows = ["CONTINUE", "", "BACK"]
			selectable = [0, 2]
	_refresh()
	queue_redraw()

func _refresh() -> void:
	var windowed:bool = win != Win.NONE and win != Win.PICKER
	for index:int in ROW_SLOTS:
		var text:String = rows[index] if index < rows.size() else ""
		var focused:bool = selectable.size() > 0 and selection < selectable.size() and selectable[selection] == index
		row_labels[index].set_text(text, Color.WHITE if focused else ITEM_COLOR)
		row_labels[index].visible = windowed
	hint_label.visible = windowed
	if win == Win.CONFIRM and stage_exists:
		if confirm_saving:
			hint_label.set_text("stage %d exists\nsaving will rewrite data" % stage_number, HINT_COLOR)
		else:
			hint_label.set_text("stage will\nremains unchanged", HINT_COLOR)
	elif win == Win.WORLD_MAP:
		hint_label.set_text("arrows move   start open   select top menu", HINT_COLOR)
	elif win == Win.ROOM:
		var room_here:String = _room_at(map_cursor)
		if room_here == "":
			hint_label.set_text("cell %d,%d - empty" % [map_cursor.x, map_cursor.y], HINT_COLOR)
		else:
			var map_cell:Vector2i = _map_cell_of(room_here)
			hint_label.set_text("%s\nmap %d,%d" % [room_here, map_cell.x, map_cell.y], HINT_COLOR)
	elif win == Win.EDITOR and editing_world:
		hint_label.set_text("doors %d   save room to keep them" % _exits_of(data).size(), HINT_COLOR)
	elif editing_world and tile_index == SPECIAL_SLOT:
		hint_label.set_text("special block   shot: mark / unmark", HINT_COLOR)
	elif editing_world and tile_index >= WEAPON_SLOT:
		hint_label.set_text("weapon item   shot: place / take", HINT_COLOR)
	elif editing_world and tile_index == SAVE_SLOT:
		hint_label.set_text("save point   shot: place / take", HINT_COLOR)
	elif editing_world and tile_index >= DOOR_SLOT:
		if tile_index == DOOR_ERASE_SLOT:
			hint_label.set_text("eraser   shot: clear door", HINT_COLOR)
		else:
			hint_label.set_text("door " + DOOR_SLOTS[tile_index - DOOR_SLOT] + "   shot: place", HINT_COLOR)
	elif editing_world:
		hint_label.set_text("y screen grid   select tile", HINT_COLOR)
	else:
		hint_label.set_text("", HINT_COLOR)
	queue_redraw()

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if win == Win.NONE:
		_process_edit(delta)
		queue_redraw()
		return
	if win == Win.PICKER:
		_process_picker()
		queue_redraw()
		return
	if win == Win.TEST:
		_process_test()
		return
	if win == Win.WORLD_MAP:
		_process_world_map()
		return
	_process_menu(delta)

func _pressed(action:String) -> bool:
	return Input.is_action_just_pressed(action) or Input.is_action_just_pressed("ui_" + action)

func _held(action:String) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_pressed("ui_" + action)

func _accept_pressed() -> bool:
	return Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept")

func _process_menu(delta:float) -> void:
	# ESC goes up one window, exactly like the BACK row: the stack is TOP,
	# WORLD_MAP, ROOM, EDITOR, so there is always a way out of it.
	if Input.is_action_just_pressed("ui_cancel"):
		var back_index:int = selectable.find(4)
		if back_index < 0:
			back_index = selectable.size() - 1
		if back_index >= 0:
			selection = back_index
			_accept()
		return
	# Stage-number browsing: hold left/right to flip faster and wrap
	# around through the lowest and highest existing number.
	if win == Win.STAGE and selectable[selection] == 0 and choose_mode:
		var left_held:bool = Input.is_action_pressed("left") or Input.is_action_pressed("ui_left")
		var right_held:bool = Input.is_action_pressed("right") or Input.is_action_pressed("ui_right")
		if left_held != right_held:
			var step:int = 1 if right_held else -1
			if _pressed("left") or _pressed("right"):
				_change_number(step)
				num_hold_time = 0.0
				num_repeat_timer = NUM_REPEAT_DELAY
				return
			num_hold_time += delta
			num_repeat_timer -= delta
			if num_repeat_timer <= 0.0:
				_change_number(step)
				num_repeat_timer = lerpf(NUM_REPEAT_START, NUM_REPEAT_MIN, clampf(num_hold_time / NUM_REPEAT_RAMP, 0.0, 1.0))
			return
		num_hold_time = 0.0
		num_repeat_timer = 0.0
	if _pressed("up"):
		selection = (selection + selectable.size() - 1) % selectable.size()
		_refresh()
	elif _pressed("down"):
		selection = (selection + 1) % selectable.size()
		_refresh()
	elif _pressed("left") or _pressed("right"):
		if win == Win.CONFIRM:
			selection = (selection + 1) % selectable.size()
			_refresh()
	elif _accept_pressed():
		_accept()

func _accept() -> void:
	var row:int = selectable[selection]
	match win:
		Win.WORLD_MAP:
			_show_window(Win.ROOM)
		Win.ROOM:
			_accept_room_row(row)
		Win.TOP:
			if row == 0:
				_enter_world_editor()
			elif row == 1:
				_enter_stage(level_library.next_free_number(), true)
			elif row == 2:
				choose_mode = true
				var start_number:int = stage_number
				if is_instance_valid(G.Player) and G.GAME.LEVEL > 0:
					start_number = G.GAME.LEVEL
				elif not level_library.level_numbers.is_empty():
					start_number = level_library.level_numbers[0]
				_enter_stage(start_number, false)
			elif row == 4:
				closed.emit()
		Win.STAGE:
			if row == 1:
				win = Win.NONE
				cursor = Vector2i(0, 0)
				_show_room_top_left()
				_refresh()
				queue_redraw()
			elif row == 2:
				test_requested.emit(data.duplicate(true))
			elif row == 4:
				choose_mode = false
				data = level_library.empty_level()
				stage_exists = false
				render_room()
				_show_room_top_left()
				_show_window(Win.TOP)
		Win.EDITOR:
			if row == 1:
				confirm_saving = true
				_show_window(Win.CONFIRM)
			elif row == 2:
				confirm_saving = false
				_show_window(Win.CONFIRM)
			elif row == 3:
				_tidy_doors()
			elif row == 4:
				if editing_world:
					_show_window(Win.ROOM)
				else:
					win = Win.NONE
					_refresh()
					queue_redraw()
		Win.CONFIRM:
			if row == 2:
				if confirm_saving:
					_do_save()
				else:
					_do_discard()
			elif row == 3:
				_show_window(Win.EDITOR)
		Win.SAVED:
			if row == 2:
				if editing_world:
					# Keep drawing the room that was just written.
					_enter_world_room(world_room_id)
				else:
					_show_window(Win.STAGE)
		Win.TEST:
			pass
	input_lock = OPEN_LOCK_SECONDS * 0.5

func _enter_stage(number:int, as_new:bool) -> void:
	stage_number = clampi(number, 1, MAX_STAGE_NUMBER)
	var loaded:Dictionary = level_library.load_level_any(stage_number)
	stage_exists = not loaded.is_empty() and not as_new
	if loaded.is_empty():
		data = level_library.empty_level()
		stage_exists = false
	else:
		data = loaded
	render_room()
	_show_room_top_left()
	_show_window(Win.STAGE)

func _change_number(step:int) -> void:
	# Wrap around: passing 1 jumps to the highest existing number and
	# passing the highest jumps back to 1.
	var highest:int = level_library.next_free_number() - 1
	if highest < 1:
		highest = 1
	stage_number += step
	if stage_number > highest:
		stage_number = 1
	elif stage_number < 1:
		stage_number = highest
	var loaded:Dictionary = level_library.load_level_any(stage_number)
	if loaded.is_empty():
		data = level_library.empty_level()
		stage_exists = false
	else:
		data = loaded
		stage_exists = true
	render_room()
	_show_window(Win.STAGE)

func _do_save() -> void:
	if editing_world:
		save_failed = not level_library.save_world_room(world_room_id, data)
		if not save_failed:
			_refresh_world_rooms()
		_show_window(Win.SAVED)
		return
	level_library.save_level(stage_number, data)
	level_library.refresh()
	stage_exists = true
	_show_window(Win.SAVED)

func _do_discard() -> void:
	if editing_world:
		_enter_world_room(world_room_id)
		return
	if stage_exists:
		data = level_library.load_level_any(stage_number)
		render_room()
		_show_window(Win.STAGE)
	else:
		choose_mode = false
		data = level_library.empty_level()
		render_room()
		_show_room_top_left()
		_show_window(Win.TOP)

# ------------------------------------------------------------- edit mode

# =============================================================
#  WORLD EDITOR
# =============================================================

# TOP -> WORLD EDITOR: the page turns into the map of the world. The cursor
# starts on the room the world starts in.
func _enter_world_editor() -> void:
	editing_world = true
	world_name = WorldState_class.DEFAULT_WORLD
	world_room_id = ""
	map_view.auto_zoom = false
	map_view.blink_cursor = true
	map_view.show_cursor = true
	_refresh_world_rooms()
	map_cursor = _start_room_map_cell()
	_clamp_map_cursor()
	map_view.refresh(world_map_rooms, null, true)
	map_view.set_cursor(map_cursor)
	_show_window(Win.WORLD_MAP)

# Re-read every room of the world from the disk, keeping the bundled rooms.
func _refresh_world_rooms() -> void:
	world_map_rooms = level_library.world_map_rooms(world_name)
	LevelLibrary.park_map_rooms(world_map_rooms)
	_patch_open_room()
	if is_instance_valid(map_view):
		# The grid is built around the start room: ten by ten cells at least,
		# the start room in the middle of it.
		map_view.start_cell = _start_room_map_cell()
		map_view.refresh(world_map_rooms, null, true)
		map_view.set_cursor(map_cursor)

# The list is read from the disk, so the room under edit would keep its old
# doors and its old save point. Patch it from memory: the map shows the room
# as it will be once SAVE ROOM writes it - including the yellow of a room
# whose save point was just put down or taken away.
func _patch_open_room() -> void:
	if not editing_world or world_room_id == "":
		return
	for value:Variant in world_map_rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		if str(room.get("id", "")) != world_room_id:
			continue
		var sides:Array[String] = []
		for exit_value:Variant in _exits_of(data):
			if not exit_value is Dictionary:
				continue
			var side:String = str((exit_value as Dictionary).get("side", ""))
			if side != "" and not sides.has(side):
				sides.append(side)
		room["exits"] = sides
		var save_here:bool = false
		for object_value:Variant in _objects_of():
			if object_value is Dictionary and str((object_value as Dictionary).get("type", "")) == "save":
				save_here = true
		room["save"] = save_here
		return

func _map_cell_of(room_id:String) -> Vector2i:
	for value:Variant in world_map_rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		if str(room.get("id", "")) == room_id:
			return room.get("map", Vector2i.ZERO)
	return Vector2i(-1, -1)

func _start_room_map_cell() -> Vector2i:
	var start:Dictionary = level_library.world_start(world_name)
	var start_room:String = str(start.get("room", ""))
	var cell:Vector2i = _map_cell_of(start_room)
	if cell.x >= 0:
		return cell
	if world_map_rooms.is_empty():
		return Vector2i.ZERO
	return (world_map_rooms[0] as Dictionary).get("map", Vector2i.ZERO)

# Which room owns this map cell (a room may take several screens).
func _room_at(cell:Vector2i) -> String:
	for value:Variant in world_map_rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		var origin:Vector2i = room.get("map", Vector2i.ZERO)
		var screens:Vector2i = room.get("screens", Vector2i.ONE)
		if Rect2i(origin, screens).has_point(cell):
			return str(room.get("id", ""))
	return ""

func _has_room(room_id:String) -> bool:
	return _map_cell_of(room_id).x >= 0

func _next_room_id() -> String:
	var index:int = 1
	while index < 1000:
		var candidate:String = "%s/room_%02d" % [world_name, index]
		if not _has_room(candidate):
			return candidate
		index += 1
	return ""

# The cursor walks the same grid the map draws: ten by ten cells at the very
# least, with the start room at the centre, so there is room for new rooms on
# every side of the world that exists today.
func _map_grid() -> Rect2i:
	return WorldMapView_class.grid_bounds(world_map_rooms, _start_room_map_cell())

func _clamp_map_cursor() -> void:
	var grid:Rect2i = _map_grid()
	map_cursor = Vector2i(
		clampi(map_cursor.x, grid.position.x, grid.position.x + grid.size.x - 1),
		clampi(map_cursor.y, grid.position.y, grid.position.y + grid.size.y - 1))

func _process_world_map() -> void:
	# SELECT walks up a level: the map sits under the top window, while START
	# opens the window of the cell the cursor stands on.
	if Input.is_action_just_pressed("select"):
		_show_window(Win.TOP)
		input_lock = OPEN_LOCK_SECONDS
		return
	if _accept_pressed():
		_show_window(Win.ROOM)
		input_lock = OPEN_LOCK_SECONDS
		return
	if Input.is_action_just_pressed("ui_cancel"):
		editing_world = false
		_show_window(Win.TOP)
		return
	var step:Vector2i = Vector2i.ZERO
	if _pressed("left"):
		step.x = -1
	elif _pressed("right"):
		step.x = 1
	elif _pressed("up"):
		step.y = -1
	elif _pressed("down"):
		step.y = 1
	if step == Vector2i.ZERO:
		return
	map_cursor += step
	_clamp_map_cursor()
	map_view.set_cursor(map_cursor)

func _accept_room_row(row:int) -> void:
	var room_id:String = _room_at(map_cursor)
	match row:
		1:
			if room_id == "":
				_create_room_here()
			else:
				_enter_world_room(room_id)
		2:
			if room_id != "":
				# A test always runs the room from disk, so the room that is
				# open right now is written first - tiles and doors alike.
				# Otherwise the sandbox would show yesterday's room and the
				# doors would look like they moved.
				if editing_world and world_room_id == room_id:
					level_library.save_world_room(world_room_id, data)
				world_test_requested.emit(room_id)
		3:
			if room_id != "":
				# The start is read from the room on disk, so the room open in
				# the editor is written first - the marker just painted counts.
				if editing_world and world_room_id == room_id:
					level_library.save_world_room(world_room_id, data)
				var room_data:Dictionary = level_library.load_world_room(room_id)
				var at:Vector2i = level_library.hero_cell_of(room_data)
				if level_library.set_world_start(world_name, room_id, at):
					_refresh_world_rooms()
				_show_window(Win.ROOM)
		4:
			map_view.show()
			_show_window(Win.WORLD_MAP)

# An empty cell becomes a fresh one-screen room, saved right away so the map
# and the room list agree, then opened in the tile editor.
func _create_room_here() -> void:
	var room_id:String = _next_room_id()
	if room_id == "":
		return
	var fresh:Dictionary = level_library.new_world_room(world_name, room_id, map_cursor)
	if not level_library.save_world_room(room_id, fresh):
		push_error("World editor: could not write " + room_id)
		return
	_refresh_world_rooms()
	_enter_world_room(room_id)

func _enter_world_room(room_id:String) -> void:
	var loaded:Dictionary = level_library.load_world_room(room_id)
	if loaded.is_empty():
		push_error("World editor: no room " + room_id)
		_show_window(Win.ROOM)
		return
	editing_world = true
	world_room_id = room_id
	_refresh_world_rooms()
	data = loaded
	_repair_doors()
	# Straight into the tile grid, exactly like EDIT STAGE does for a classic
	# level: the window stack (SAVE ROOM / DISCARD / BACK) is reached with G
	# from there. Opening the stack instead left the author stuck in a menu.
	win = Win.NONE
	cursor = Vector2i(0, 0)
	render_room()
	_show_room_top_left()
	_refresh()
	queue_redraw()
	input_lock = OPEN_LOCK_SECONDS

# Every doorway of the room under edit: a frame and an arrow that shows the
# way it opens. A door standing in a wall is drawn red - the hero can never
# stand on it, so it would never fire.
func _draw_world_exits() -> void:
	if not editing_world:
		return
	var exit_values:Variant = data.get("exits", [])
	if not exit_values is Array:
		return
	var cam = G.CAM
	var cell_offset:float = _cell_offset()
	var box:float = G.Box_W
	for value:Variant in (exit_values as Array):
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		var cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		if cell.x < 0 or cell.y < 0:
			continue
		var top_left:Vector2 = Vector2((cell.x + cell_offset) * box, (cell.y + cell_offset) * box) + Vector2(cam.position)
		var colour:Color = DOOR_COLOR
		if str(doorway.get("to", "")) == "":
			colour = DOOR_DIM_COLOR
		elif not _door_cell_is_free(cell):
			colour = DOOR_BAD_COLOR
		draw_rect(Rect2(top_left, Vector2(box, box)), colour, false, 1.0)
		_draw_side_arrow(top_left + Vector2(box, box) * 0.5, str(doorway.get("side", "east")), colour, box)

func _draw_side_arrow(center:Vector2, side:String, colour:Color, box:float) -> void:
	var half:float = box * 0.22
	var points:PackedVector2Array = PackedVector2Array()
	match side:
		"north":
			points = PackedVector2Array([center + Vector2(0.0, -half * 1.5), center + Vector2(-half, half * 0.7), center + Vector2(half, half * 0.7)])
		"south":
			points = PackedVector2Array([center + Vector2(0.0, half * 1.5), center + Vector2(-half, -half * 0.7), center + Vector2(half, -half * 0.7)])
		"west":
			points = PackedVector2Array([center + Vector2(-half * 1.5, 0.0), center + Vector2(half * 0.7, -half), center + Vector2(half * 0.7, half)])
		_:
			points = PackedVector2Array([center + Vector2(half * 1.5, 0.0), center + Vector2(-half * 0.7, -half), center + Vector2(-half * 0.7, half)])
	draw_colored_polygon(points, colour)

# The objects of the room are drawn the way the game draws them: a save point
# is the green checkpoint square of the world, and the room that holds one
# turns yellow on the map by itself.
# The special blocks of the room: concrete with the yellow tint the game draws
# on it, so the author sees exactly what the beam can move.
func _draw_special_blocks() -> void:
	if not data.has("special"):
		return
	var cam = G.CAM
	var cell_offset:float = _cell_offset()
	var box:float = G.Box_W
	for entry:Variant in _special_cells_of():
		var point:Array = entry
		var top_left:Vector2 = Vector2((float(point[0]) + cell_offset) * box, (float(point[1]) + cell_offset) * box) + Vector2(cam.position)
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), Color(SPECIAL_COLOR.r, SPECIAL_COLOR.g, SPECIAL_COLOR.b, 0.38), true)
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), SPECIAL_COLOR, false, 1.0)

func _draw_world_objects() -> void:
	if not editing_world or not data.has("objects"):
		return
	var cam = G.CAM
	var cell_offset:float = _cell_offset()
	var box:float = G.Box_W
	for value:Variant in _objects_of():
		if not value is Dictionary:
			continue
		var entry:Dictionary = value
		var cell:Vector2i = WorldState_class.cell_from_array(entry.get("cell", []), Vector2i(-1, -1))
		if cell.x < 0 or cell.y < 0:
			continue
		var top_left:Vector2 = Vector2((cell.x + cell_offset) * box, (cell.y + cell_offset) * box) + Vector2(cam.position)
		match str(entry.get("type", "")):
			"weapon":
				var weapon_colour:Color = Weapons_class.colour_of(str(entry.get("weapon", "")))
				var weapon_inset:float = box * 0.2
				draw_rect(Rect2(top_left + Vector2(weapon_inset, weapon_inset), Vector2(box - 2.0 * weapon_inset, box - 2.0 * weapon_inset)), weapon_colour, false, 1.0)
				draw_rect(Rect2(top_left + Vector2(box * 0.4, box * 0.4), Vector2(box * 0.2, box * 0.2)), weapon_colour, true)
			"save":
				var inset:float = box * 0.2
				draw_rect(Rect2(top_left + Vector2(inset, inset), Vector2(box - 2.0 * inset, box - 2.0 * inset)), SAVE_COLOR, false, 1.0)
				draw_rect(Rect2(top_left + Vector2(box * 0.4, box * 0.4), Vector2(box * 0.2, box * 0.2)), SAVE_COLOR, true)

# ---------------- doors of a world room ----------------

func _exits_of(room_data:Dictionary) -> Array:
	var value:Variant = room_data.get("exits", [])
	return value if value is Array else []

func _door_at_cell(cell:Vector2i) -> Dictionary:
	return LevelLibrary.door_at(data, cell)

func _objects_of() -> Array:
	var value:Variant = data.get("objects", [])
	return (value as Array).duplicate() if value is Array else []

# The cell has to be walkable: a door inside concrete can never fire.
func _cell_is_walkable(cell:Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0:
		return true
	var rows:Array = data.get("tiles", [])
	if cell.y >= rows.size():
		return false
	var row:Variant = rows[cell.y]
	if not row is Array or cell.x >= (row as Array).size():
		return false
	return int((row as Array)[cell.x]) < G.Tile.BRICKS

func _door_cell_is_free(cell:Vector2i) -> bool:
	return _cell_is_walkable(cell)

func _neighbor_room(side:String) -> Dictionary:
	var own:Vector2i = _map_cell_of(world_room_id)
	if own.x < 0:
		return {}
	return level_library.neighbor_room(world_map_rooms, own, side)

# A door is put down like a tile: it lives in the room data while the room is
# open and reaches the disk with SAVE ROOM only. Nothing is ever written into
# another room behind the author's back - a door belongs to the room it is
# drawn in, so what the editor shows is what the room contains.
func _place_door(cell:Vector2i, side:String) -> void:
	if not editing_world:
		return
	if not _door_cell_is_free(cell):
		hint_label.set_text("door: that cell is solid", DOOR_BAD_COLOR)
		return
	# The same cell can only hold one door: the old one leaves with its pair.
	var existing:Dictionary = _door_at_cell(cell)
	if not existing.is_empty():
		if str(existing.get("side", "")) == side:
			return
		_remove_door(cell)
	var neighbour:Dictionary = _neighbor_room(side)
	if neighbour.is_empty():
		# Laid out before its room exists: drawn grey, asleep, no transition
		# until a room is built next to this one.
		data["exits"] = LevelLibrary.set_exit_entry(_exits_of(data), cell, side, "", Vector2i(-1, -1))
		hint_label.set_text("door: no room behind it yet", DOOR_BAD_COLOR)
		queue_redraw()
		return
	var target_id:String = str(neighbour.get("id", ""))
	var target_data:Dictionary = level_library.load_world_room(target_id)
	if target_data.is_empty():
		return
	var entry:Vector2i = level_library.door_entry_cell(target_data, side, cell)
	data["exits"] = LevelLibrary.set_exit_entry(_exits_of(data), cell, side, target_id, entry)
	hint_label.set_text("door " + side + "   save room to keep it", HINT_COLOR)
	queue_redraw()

# One door per direction: a room keeps the first door of each side and drops
# the copies, plus any door standing inside a wall (it could never fire). This
# is the broom for a room that grew doors while the rules were still moving.
func _tidy_doors() -> void:
	if not editing_world:
		return
	_repair_doors()
	var exits:Array = _exits_of(data)
	var seen_sides:Array[String] = []
	var kept:Array = []
	for value:Variant in exits:
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		var side:String = str(doorway.get("side", ""))
		var cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		if cell.x < 0 or cell.y < 0 or not _cell_is_walkable(cell):
			continue
		if seen_sides.has(side):
			continue
		seen_sides.append(side)
		kept.append(doorway)
	data["exits"] = kept
	hint_label.set_text("doors %d -> %d   save room to keep it" % [exits.size(), kept.size()], HINT_COLOR)
	_refresh_world_rooms()
	queue_redraw()

# The eraser takes away whatever stands on the cell: a door of this room, or
# an object like the save point. A room owns its doors and its objects, and no
# other room is ever written behind the author's back.
func _erase_at(cell:Vector2i) -> void:
	if not _door_at_cell(cell).is_empty():
		_remove_door(cell)
		hint_label.set_text("door removed   save room to keep it", HINT_COLOR)
		return
	if _take_object_at(cell):
		return
	hint_label.set_text("nothing to erase here", HINT_COLOR)

func _take_object_at(cell:Vector2i) -> bool:
	var objects:Array = _objects_of()
	var kept:Array = []
	var found:String = ""
	for value:Variant in objects:
		if value is Dictionary:
			var at:Vector2i = WorldState_class.cell_from_array((value as Dictionary).get("cell", []), Vector2i(-1, -1))
			if at == cell:
				found = str((value as Dictionary).get("type", ""))
				continue
		kept.append(value)
	if found == "":
		return false
	data["objects"] = kept
	_refresh_world_rooms()
	hint_label.set_text(("save point removed" if found == "save" else "object removed") + "   save room to keep it", HINT_COLOR)
	queue_redraw()
	return true

# A save point is an object, not a tile: the world map reads it as the yellow
# checkpoint room. One per room - putting a new one moves the checkpoint.
func _toggle_save_point(cell:Vector2i, take_only:bool) -> void:
	if not _cell_is_walkable(cell):
		hint_label.set_text("save point needs a free cell", DOOR_BAD_COLOR)
		return
	var objects:Array = _objects_of()
	var kept:Array = []
	var had:bool = false
	for value:Variant in objects:
		if value is Dictionary and str((value as Dictionary).get("type", "")) == "save":
			var at:Vector2i = WorldState_class.cell_from_array((value as Dictionary).get("cell", []), Vector2i(-1, -1))
			if at == cell:
				had = true
				continue
			if not take_only:
				continue
		kept.append(value)
	if had or take_only:
		data["objects"] = kept
		hint_label.set_text("save point taken   save room to keep it", HINT_COLOR)
	else:
		kept.append({"type": "save", "cell": [cell.x, cell.y]})
		data["objects"] = kept
		hint_label.set_text("save point   save room to keep it", HINT_COLOR)
	queue_redraw()

# A weapon lies in the room like gold: the hero takes it on the cell and keeps
# it only by saving at a save point. Firing at the same spot again takes the
# item away, the way the save brush works.
func _place_weapon_item(cell:Vector2i, weapon_id:String) -> void:
	# Items lie in rooms. The world map (Win.WORLD_MAP) holds cells and doors
	# only; a room of a world is edited with editing_world set, so the guard
	# has to look at the window, not at the flag.
	if win == Win.WORLD_MAP:
		hint_label.set_text("weapons live in rooms", DOOR_BAD_COLOR)
		return
	if not _cell_is_walkable(cell):
		hint_label.set_text("weapon needs a free cell", DOOR_BAD_COLOR)
		return
	var objects:Array = _objects_of()
	var kept:Array = []
	var had:bool = false
	for value:Variant in objects:
		if value is Dictionary:
			var at:Vector2i = WorldState_class.cell_from_array((value as Dictionary).get("cell", []), Vector2i(-1, -1))
			if at == cell:
				var is_same:bool = str((value as Dictionary).get("type", "")) == "weapon" and str((value as Dictionary).get("weapon", "")) == weapon_id
				if is_same:
					had = true
				continue
		kept.append(value)
	if not had:
		kept.append({"type": "weapon", "weapon": weapon_id, "cell": [cell.x, cell.y]})
	data["objects"] = kept
	hint_label.set_text(("weapon taken" if had else "weapon " + Weapons_class.name_of(weapon_id).to_lower()) + "   save room to keep it", HINT_COLOR)
	queue_redraw()

# The special block: concrete the beam guns can move. The brush lays a concrete
# tile and marks it, a second shot takes the mark away (the concrete stays).
func _toggle_special_block(cell:Vector2i, erase_only:bool) -> void:
	var rows:Array = data.get("tiles", [])
	if cell.x < 0 or cell.y < 0 or cell.y >= rows.size():
		return
	var row:Variant = rows[cell.y]
	if not row is Array or cell.x >= (row as Array).size():
		return
	var cells:Array = _special_cells_of()
	var index:int = cells.find([cell.x, cell.y])
	if erase_only:
		if index < 0:
			hint_label.set_text("no special block here", DOOR_BAD_COLOR)
			return
		cells.remove_at(index)
		data["special"] = cells
		hint_label.set_text("special block unmarked   save room to keep it", HINT_COLOR)
		queue_redraw()
		return
	if index >= 0:
		cells.remove_at(index)
		hint_label.set_text("special block unmarked   save room to keep it", HINT_COLOR)
	else:
		cells.append([cell.x, cell.y])
		var rows_array:Array = data["tiles"]
		rows_array[cell.y][cell.x] = G.Tile.SOLID
		hint_label.set_text("special block   save room to keep it", HINT_COLOR)
	data["special"] = cells
	render_room()
	queue_redraw()

func _special_cells_of() -> Array:
	var value:Variant = data.get("special", [])
	var cells:Array = []
	if value is Array:
		for entry:Variant in (value as Array):
			if entry is Array and (entry as Array).size() >= 2:
				cells.append([int((entry as Array)[0]), int((entry as Array)[1])])
	return cells

func _remove_door(cell:Vector2i) -> void:
	if not editing_world:
		return
	var current:Dictionary = _door_at_cell(cell)
	if current.is_empty():
		return
	data["exits"] = LevelLibrary.drop_exit_entry(_exits_of(data), cell)
	queue_redraw()

# A door without a target gets one as soon as a room stands next to it, and
# its pair is queued as well - the author may lay out the shell first.
func _repair_doors() -> void:
	if not editing_world:
		return
	var exits:Array = _exits_of(data)
	var repaired:bool = false
	for value:Variant in exits:
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		if str(doorway.get("to", "")) != "":
			continue
		var side:String = str(doorway.get("side", ""))
		var neighbour:Dictionary = _neighbor_room(side)
		if neighbour.is_empty():
			continue
		var target_id:String = str(neighbour.get("id", ""))
		var target_data:Dictionary = level_library.load_world_room(target_id)
		if target_data.is_empty():
			continue
		var cell:Vector2i = WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1))
		var entry:Vector2i = level_library.door_entry_cell(target_data, side, cell)
		doorway["to"] = target_id
		doorway["at"] = [entry.x, entry.y]
		repaired = true
	if repaired:
		queue_redraw()


# =============================================================
#  SCREEN GRID
# =============================================================

# A world room is cut into camera screens of SCREEN_CELLS. The lines show
# where a screen ends, so a room is drawn to the map cell it takes.
func _draw_screen_grid() -> void:
	var cam = G.CAM
	var cell:float = G.Box_W
	var screen_cells:Vector2i = WorldState_class.SCREEN_CELLS
	var cell_offset:float = _cell_offset()
	var last_column:int = screen_cells.x * 4
	for column:int in range(0, last_column + 1):
		if column % screen_cells.x != 0:
			continue
		var x:float = (column + cell_offset) * cell + cam.position.x
		if x < 0.0 or x > size.x:
			continue
		draw_rect(Rect2(x, 0.0, 1.0, size.y), SCREEN_GRID_COLOR, true)
	var last_row:int = screen_cells.y * 3
	for row:int in range(0, last_row + 1):
		if row % screen_cells.y != 0:
			continue
		var y:float = (row + cell_offset) * cell + cam.position.y
		if y < 0.0 or y > size.y:
			continue
		draw_rect(Rect2(0.0, y, size.x, 1.0), SCREEN_GRID_COLOR, true)

func _process_edit(delta:float) -> void:
	if Input.is_action_just_pressed("editor_grid"):
		screen_grid_on = not screen_grid_on
		queue_redraw()
		return
	if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_cancel"):
		_show_window(Win.EDITOR)
		input_lock = OPEN_LOCK_SECONDS
		return
	if Input.is_action_just_pressed("select"):
		win = Win.PICKER
		input_lock = OPEN_LOCK_SECONDS
		_refresh()
		return
	var moved:bool = false
	var step:Vector2i = Vector2i.ZERO
	if _held("left"):
		step.x = -1
	elif _held("right"):
		step.x = 1
	if _held("up"):
		step.y = -1
	elif _held("down"):
		step.y = 1
	if step != Vector2i.ZERO:
		if repeat_timer <= 0.0:
			var next:Vector2i = cursor + step
			next.x = clampi(next.x, 0, int(data.width) - 1)
			next.y = clampi(next.y, 0, int(data.height) - 1)
			if next != cursor:
				cursor = next
				moved = true
				update_editor_camera()
			repeat_timer = REPEAT_RATE if repeat_active else REPEAT_DELAY
			repeat_active = true
		repeat_timer -= delta
	else:
		repeat_timer = 0.0
		repeat_active = false
	# The door slots and the save point do not paint tiles: a tap puts the
	# chosen object on the cursor cell, the eraser slot takes it away.
	if tile_index >= DOOR_SLOT:
		if tile_index == SPECIAL_SLOT:
			if Input.is_action_just_pressed("shoot_left"):
				_toggle_special_block(cursor, false)
			elif Input.is_action_just_pressed("shoot_right"):
				_toggle_special_block(cursor, true)
		elif tile_index >= WEAPON_SLOT:
			if Input.is_action_just_pressed("shoot_left") or Input.is_action_just_pressed("shoot_right"):
				_place_weapon_item(cursor, Weapons_class.PICKABLE[tile_index - WEAPON_SLOT])
		elif tile_index == SAVE_SLOT:
			if Input.is_action_just_pressed("shoot_left"):
				_toggle_save_point(cursor, false)
			elif Input.is_action_just_pressed("shoot_right"):
				_toggle_save_point(cursor, true)
		elif Input.is_action_just_pressed("shoot_left"):
			if tile_index == DOOR_ERASE_SLOT:
				_erase_at(cursor)
			else:
				_place_door(cursor, DOOR_SLOTS[tile_index - DOOR_SLOT])
		elif Input.is_action_just_pressed("shoot_right"):
			_erase_at(cursor)
		if moved:
			queue_redraw()
		return
	if Input.is_action_just_pressed("shoot_left"):
		_paint(cursor)
	elif Input.is_action_pressed("shoot_right"):
		brush_on = true
		if moved or last_painted != cursor:
			_paint(cursor)
	else:
		brush_on = false
		last_painted = Vector2i(-1, -1)
	if moved or Input.is_action_just_pressed("shoot_left") or brush_on:
		queue_redraw()

func _paint(cell:Vector2i) -> void:
	if tile_index >= DOOR_SLOT:
		return
	var value:int = PALETTE[tile_index]
	var rows_array:Array = data["tiles"]
	rows_array[cell.y][cell.x] = value
	last_painted = cell
	render_room()

func _process_picker() -> void:
	if Input.is_action_just_pressed("select") or Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_cancel"):
		win = Win.NONE
		input_lock = OPEN_LOCK_SECONDS
		_refresh()
		return
	# The palette is a table of icons, so the cursor walks it like a table:
	# left/right along the row, up/down between the rows.
	var step:Vector2i = Vector2i.ZERO
	if _pressed("left"):
		step.x = -1
	elif _pressed("right"):
		step.x = 1
	elif _pressed("up"):
		step.y = -1
	elif _pressed("down"):
		step.y = 1
	if step == Vector2i.ZERO:
		return
	var columns:int = _picker_columns()
	var row:int = tile_index / columns + step.y
	var column:int = posmod(tile_index % columns + step.x, columns)
	var next:int = row * columns + column
	if next < 0 or next >= PICKER_SLOTS:
		return
	tile_index = next
	queue_redraw()

func _process_test() -> void:
	if _pressed("up"):
		selection = (selection + selectable.size() - 1) % selectable.size()
		_refresh()
	elif _pressed("down"):
		selection = (selection + 1) % selectable.size()
		_refresh()
	elif _accept_pressed():
		var row:int = selectable[selection]
		if row == 0:
			G.GAME.gameplay_active = true
			hide()
		elif row == 2:
			test_exited.emit()
		input_lock = OPEN_LOCK_SECONDS

# The game asks for this window when START is pressed during a test run.
func open_test_window() -> void:
	G.GAME.gameplay_active = false
	_show_window(Win.TEST)
	show()
	input_lock = OPEN_LOCK_SECONDS

# ------------------------------------------------------------------ draw

func _draw() -> void:
	if win == Win.WORLD_MAP:
		hint_label.position = Vector2(LETTER, size.y - 2.0 * LETTER - 2.0)
		hint_label.size = Vector2(maxf(size.x - 2.0 * LETTER, 1.0), 2.0 * LETTER)
		return
	if win == Win.NONE:
		_draw_grid()
		_draw_special_blocks()
		_draw_world_exits()
		_draw_world_objects()
		_draw_cursor()
		return
	if win == Win.PICKER:
		_draw_picker()
		return
	_draw_panel(Rect2(Vector2.ZERO, size), PANEL_H)
	# Labels sit over the panel like the options window's rows.
	var panel:Rect2 = _panel_rect(PANEL_H)
	for index:int in ROW_SLOTS:
		row_labels[index].position = panel.position + Vector2(LETTER, ROW_TOP + float(index) * ROW_PITCH)
		row_labels[index].size = Vector2(maxf(panel.size.x - 2.0 * LETTER, 1.0), LETTER)
	hint_label.position = panel.position + Vector2(LETTER, panel.size.y - 2.0 * LETTER - 2.0)
	hint_label.size = Vector2(maxf(panel.size.x - 2.0 * LETTER, 1.0), 2.0 * LETTER)

func _panel_rect(height:float) -> Rect2:
	return Rect2(size.x * (0.5 - WIDTH_RATIO / 2.0), size.y * 0.5 - height * 0.5, size.x * WIDTH_RATIO, height)

func _draw_panel(_full:Rect2, height:float) -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, _panel_rect(height))

func _draw_grid() -> void:
	var cam = G.CAM
	var origin:Vector2 = Vector2(cam.position)
	var top_left:Vector2 = -origin
	var cell:float = G.Box_W
	var first_x:int = floori(top_left.x / cell)
	var first_y:int = floori(top_left.y / cell)
	for column:int in range(first_x, first_x + 22):
		var x:float = column * cell + origin.x
		if x < 0.0 or x > size.x:
			continue
		draw_rect(Rect2(x, 0.0, 1.0, size.y), GRID_COLOR, true)
	for row:int in range(first_y, first_y + 13):
		var y:float = row * cell + origin.y
		if y < 0.0 or y > size.y:
			continue
		draw_rect(Rect2(0.0, y, size.x, 1.0), GRID_COLOR, true)
	if editing_world and screen_grid_on:
		_draw_screen_grid()

func _draw_cursor() -> void:
	if Time.get_ticks_msec() % CURSOR_BLINK_MSEC >= CURSOR_BLINK_MSEC * 5 / 8:
		return
	var cam = G.CAM
	var cell_offset:float = _cell_offset()
	var top_left:Vector2 = Vector2((cursor.x + cell_offset) * G.Box_W, (cursor.y + cell_offset) * G.Box_W) + Vector2(cam.position)
	var rect:Rect2 = Rect2(top_left, Vector2(G.Box_W, G.Box_W))
	_draw_outline(rect, 2.0, Color.WHITE)

func _draw_outline(rect:Rect2, width:float, color:Color) -> void:
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - width), Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, width), Vector2(width, rect.size.y - 2.0 * width)), color, true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x - width, width), Vector2(width, rect.size.y - 2.0 * width)), color, true)

# How many icons fit in a row: the panel keeps a 16 px margin on each side, so
# the table never runs off the viewport. Drawing and navigation share it.
func _picker_columns() -> int:
	var icon:float = G.Box_W
	var gap:float = 4.0
	var usable:float = size.x - 2.0 * PICKER_MARGIN - 2.0 * LETTER
	var columns:int = int(floor((usable + gap) / (icon + gap)))
	return clampi(columns, 1, mini(PICKER_COLUMNS, PICKER_SLOTS))

func _draw_picker() -> void:
	var icon:float = G.Box_W
	var gap:float = 4.0
	var columns:int = _picker_columns()
	var rows:int = int(ceil(float(PICKER_SLOTS) / float(columns)))
	var width:float = float(columns) * (icon + gap) - gap
	var height:float = float(rows) * (icon + gap) - gap
	var panel:Rect2 = Rect2((size.x - width) * 0.5 - LETTER, (size.y - height) * 0.5 - LETTER, width + 2.0 * LETTER, height + 2.0 * LETTER)
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, panel)
	var tile_set:TileSet = G.GAME.Stage_TILES.tile_set
	var source:TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
	for index:int in PICKER_SLOTS:
		var x:float = panel.position.x + LETTER + float(index % columns) * (icon + gap)
		var y:float = panel.position.y + LETTER + float(index / columns) * (icon + gap)
		var rect:Rect2 = Rect2(x, y, icon, icon)
		if index >= DOOR_SLOT and index < DOOR_ERASE_SLOT:
			# A door: a dark cell with an arrow through it.
			var side:String = DOOR_SLOTS[index - DOOR_SLOT]
			draw_rect(rect, Color(0.08, 0.08, 0.08), true)
			draw_rect(rect, DOOR_COLOR, false, 1.0)
			_draw_side_arrow(rect.get_center(), side, DOOR_COLOR, icon)
		elif index == SPECIAL_SLOT:
			# A special block: a bright yellow plate with soft corners.
			var plate:StyleBoxFlat = StyleBoxFlat.new()
			plate.bg_color = SPECIAL_COLOR
			plate.set_corner_radius_all(4)
			plate.anti_aliasing = false
			draw_style_box(plate, Rect2(rect.position + Vector2(2.0, 2.0), Vector2(icon - 4.0, icon - 4.0)))
		elif index >= WEAPON_SLOT:
			# A weapon pickup: a dark cell with the gun's square-and-dot sign.
			var pickup:String = Weapons_class.PICKABLE[index - WEAPON_SLOT]
			var pickup_colour:Color = Weapons_class.colour_of(pickup)
			draw_rect(rect, Color(0.08, 0.08, 0.08), true)
			var pickup_inset:float = icon * 0.25
			draw_rect(Rect2(rect.position + Vector2(pickup_inset, pickup_inset), Vector2(icon - 2.0 * pickup_inset, icon - 2.0 * pickup_inset)), pickup_colour, false, 1.0)
			draw_rect(Rect2(rect.position + Vector2(icon * 0.4, icon * 0.4), Vector2(icon * 0.2, icon * 0.2)), pickup_colour, true)
		elif index == SAVE_SLOT:
			# A save point: the yellow checkpoint square of the world.
			draw_rect(rect, Color(0.08, 0.08, 0.08), true)
			draw_rect(rect, SAVE_COLOR, false, 1.0)
			var inset:float = icon * 0.3
			draw_rect(Rect2(rect.position + Vector2(inset, inset), Vector2(icon - 2.0 * inset, icon - 2.0 * inset)), SAVE_COLOR, true)
		elif index == DOOR_ERASE_SLOT:
			# The door eraser: a crossed out door.
			draw_rect(rect, Color(0.08, 0.08, 0.08), true)
			draw_rect(rect, DOOR_BAD_COLOR, false, 1.0)
			draw_line(rect.position + Vector2(4.0, 4.0), rect.position + Vector2(icon - 4.0, icon - 4.0), DOOR_BAD_COLOR, 1.0)
			draw_line(rect.position + Vector2(icon - 4.0, 4.0), rect.position + Vector2(4.0, icon - 4.0), DOOR_BAD_COLOR, 1.0)
		else:
			var value:int = PALETTE[index]
			if value != G.EMPTY_CELL and source != null:
				draw_texture_rect_region(source.texture, rect, source.get_tile_texture_region(Vector2i(value, 0)))
			else:
				draw_rect(rect, Color(0.08, 0.08, 0.08), true)
		if index == tile_index:
			var blink:bool = Time.get_ticks_msec() % CURSOR_BLINK_MSEC < CURSOR_BLINK_MSEC * 5 / 8
			if blink:
				_draw_outline(rect, 2.0, Color.WHITE)
