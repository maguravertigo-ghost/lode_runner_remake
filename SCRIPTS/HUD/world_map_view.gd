## World map of the metroidvania mode, drawn the way the design sketch says:
## every room is a tile of 8x8 pixels per screen, a room without special
## purpose is a grey square, a save room is yellow, the walls are white lines
## and an exit is a two pixel gap in the middle of its wall. Only the screens
## the hero has actually stood in are drawn - everything else stays fog, so
## the map fills up as the world is explored.
##
## The hero himself is a small square blinking white and dark in the middle of
## the cell of the room he is standing in, so the map answers "where am I" at a
## glance.
##
## The same view is meant for the world editor later: it can reveal the whole
## world and draw a cursor over the room grid.
class_name WorldMapView_class
extends Control

const TILE:int = 8
const GAP:float = 2.0
# The map is a grid of at least ten by ten cells with the room the hero starts
# in at its centre: a young world of two rooms still reads as a map, and there
# is room to grow into instead of a grid that ends at the last room built.
const MIN_GRID:Vector2i = Vector2i(10, 10)
const GRID_LINE_COLOR:Color = Color(0.55, 0.55, 0.60, 0.18)
const ROOM_COLOR:Color = Color(0.55, 0.55, 0.55)
const SAVE_COLOR:Color = Color(0.95, 0.82, 0.25)
const WALL_COLOR:Color = Color(0.95, 0.95, 0.95)
const FOG_COLOR:Color = Color(0.07, 0.07, 0.09, 0.75)
const SCREEN_LABEL_COLOR:Color = Color(0.85, 0.85, 0.85)
# Cursor: a fast dark-white blink, 8 times a second.
const CURSOR_BLINK_SECONDS:float = 0.12
const CURSOR_ON_COLOR:Color = Color(1.0, 1.0, 1.0)
const CURSOR_OFF_COLOR:Color = Color(0.12, 0.12, 0.14)
# The hero marker: a slow-ish white/dark blink in the middle of his room cell
# (the cursor above is fast on purpose - they must not read the same).
const HERO_BLINK_SECONDS:float = 0.25
const HERO_ON_COLOR:Color = Color(1.0, 1.0, 1.0)
const HERO_OFF_COLOR:Color = Color(0.08, 0.08, 0.10)
const HERO_FRAME_COLOR:Color = Color(1.0, 1.0, 1.0, 0.85)

# From LevelLibrary.world_map_rooms(): id, name, map, screens, exits, save.
var rooms:Array = []
var world:WorldState_class = null
var reveal_all:bool = false
var show_cursor:bool = false
# The map cell of the room the hero starts in: the grid is built around it.
var start_cell:Vector2i = Vector2i(-4096, -4096)
var cursor:Vector2i = Vector2i.ZERO
# Where the map is painted inside this control (the pause menu keeps the tab
# bar above it free).
var view_area:Rect2 = Rect2(0.0, 22.0, 320.0, 128.0)
# The tile is 8x8 pixels by design - one cell is one camera screen and the
# hero himself is 16 px, so the map is read at its real scale. `auto_zoom`
# (kept for a tiny world) scales the grid up, but the default is the plain
# 8 px grid the author asked for.
var zoom:int = 1
var auto_zoom:bool = false
# The author's cursor blinks dark/white so it stands out over grey rooms.
var blink_cursor:bool = true
var cursor_blink_timer:float = 0.0
var cursor_on:bool = true
var hero_blink_timer:float = 0.0
var hero_on:bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func refresh(map_rooms:Array, state:WorldState_class, reveal:bool) -> void:
	rooms = map_rooms
	world = state
	reveal_all = reveal
	if auto_zoom:
		zoom = fit_zoom()
	queue_redraw()

# How much the 8 px grid can be scaled without leaving view_area.
func fit_zoom() -> int:
	var bounds:Rect2i = _room_bounds()
	var need:Vector2 = Vector2(bounds.size) * float(TILE)
	if need.x <= 0.0 or need.y <= 0.0:
		return 1
	var fit:int = mini(
		int(floor(view_area.size.x / need.x)),
		int(floor(view_area.size.y / need.y)))
	return clampi(fit, 1, 4)

func tile_size() -> float:
	return float(TILE * zoom)

func _process(delta:float) -> void:
	if not visible:
		return
	if show_cursor and blink_cursor:
		cursor_blink_timer += delta
		if cursor_blink_timer >= CURSOR_BLINK_SECONDS:
			cursor_blink_timer = 0.0
			cursor_on = not cursor_on
			queue_redraw()
	if not _hero_room().is_empty():
		hero_blink_timer += delta
		if hero_blink_timer >= HERO_BLINK_SECONDS:
			hero_blink_timer = 0.0
			hero_on = not hero_on
			queue_redraw()

func set_cursor(cell:Vector2i) -> void:
	if cursor == cell:
		return
	cursor = cell
	queue_redraw()

# The grid cell under a point of this control, or (-1,-1) outside the map.
func cursor_from_position(point:Vector2) -> Vector2i:
	var origin:Vector2 = _origin()
	var tile:float = tile_size()
	var cell:Vector2i = Vector2i(floori((point.x - origin.x) / tile), floori((point.y - origin.y) / tile))
	return cell

## The grid of the map: the rooms' own bounds, widened to MIN_GRID cells
## around the start room so that room always sits in the middle.
static func grid_bounds(map_rooms:Array, start:Vector2i) -> Rect2i:
	var min_cell:Vector2i = Vector2i(4096, 4096)
	var max_cell:Vector2i = Vector2i(-4096, -4096)
	var found:bool = false
	for room_value:Variant in map_rooms:
		if not room_value is Dictionary:
			continue
		var room:Dictionary = room_value
		var cell:Vector2i = room.get("map", Vector2i.ZERO)
		var screens:Vector2i = room.get("screens", Vector2i.ONE)
		min_cell = Vector2i(mini(min_cell.x, cell.x), mini(min_cell.y, cell.y))
		max_cell = Vector2i(maxi(max_cell.x, cell.x + screens.x), maxi(max_cell.y, cell.y + screens.y))
		found = true
	var anchor:Vector2i = start
	if anchor.x < -1000:
		anchor = (min_cell + max_cell) / 2 if found else Vector2i.ZERO
	var box_min:Vector2i = anchor - MIN_GRID / 2
	var box_max:Vector2i = box_min + MIN_GRID
	if found:
		min_cell = Vector2i(mini(min_cell.x, box_min.x), mini(min_cell.y, box_min.y))
		max_cell = Vector2i(maxi(max_cell.x, box_max.x), maxi(max_cell.y, box_max.y))
	else:
		min_cell = box_min
		max_cell = box_max
	return Rect2i(min_cell, max_cell - min_cell)

func _draw() -> void:
	draw_rect(view_area, FOG_COLOR, true)
	var grid:Rect2i = _room_bounds()
	var grid_tile:float = tile_size()
	var grid_origin:Vector2 = _origin()
	# One faint line per cell: the author sees the cells the rooms are laid
	# into, not just the rooms that exist today.
	for column:int in grid.size.x + 1:
		var line_x:float = grid_origin.x + (float(grid.position.x) + float(column)) * grid_tile
		draw_line(Vector2(line_x, grid_origin.y + float(grid.position.y) * grid_tile),
			Vector2(line_x, grid_origin.y + float(grid.position.y + grid.size.y) * grid_tile), GRID_LINE_COLOR, 1.0)
	for row:int in grid.size.y + 1:
		var line_y:float = grid_origin.y + (float(grid.position.y) + float(row)) * grid_tile
		draw_line(Vector2(grid_origin.x + float(grid.position.x) * grid_tile, line_y),
			Vector2(grid_origin.x + float(grid.position.x + grid.size.x) * grid_tile, line_y), GRID_LINE_COLOR, 1.0)
	if rooms.is_empty():
		return
	var origin:Vector2 = grid_origin
	for room_value:Variant in rooms:
		if room_value is Dictionary:
			_draw_room(room_value, origin)
	_draw_hero(origin)
	if show_cursor:
		var cursor_pos:Vector2 = origin + Vector2(cursor) * tile_size()
		var cursor_tile:float = tile_size()
		var cursor_colour:Color = CURSOR_ON_COLOR if (not blink_cursor or cursor_on) else CURSOR_OFF_COLOR
		# A one-pixel frame plus a heavier corner: readable on an 8 px cell
		# without painting over the room the author is looking at.
		draw_rect(Rect2(cursor_pos, Vector2(cursor_tile, cursor_tile)), cursor_colour, false, 1.0)
		draw_rect(Rect2(cursor_pos - Vector2(1, 1), Vector2(cursor_tile + 2, cursor_tile + 2)), cursor_colour, false, 1.0)

# The room the hero is in, as the map describes rooms.
func _hero_room() -> Dictionary:
	if world == null or world.room == "":
		return {}
	for room_value:Variant in rooms:
		if not room_value is Dictionary:
			continue
		var room:Dictionary = room_value
		if str(room.get("id", "")) == world.room:
			return room
	return {}

# A white/dark square in the middle of the hero's cell: the answer to "where
# am I" on a map made of 8 px cells.
func _draw_hero(origin:Vector2) -> void:
	var room:Dictionary = _hero_room()
	if room.is_empty():
		return
	var tile:float = tile_size()
	var screens:Vector2i = room.get("screens", Vector2i.ONE)
	var cell:Vector2i = room.get("map", Vector2i.ZERO)
	var spot:Vector2 = origin + (Vector2(cell) + Vector2(screens) * 0.5) * tile
	var side:float = maxf(3.0, floorf(tile * 0.5))
	var top_left:Vector2 = spot - Vector2(side, side) * 0.5
	draw_rect(Rect2(top_left, Vector2(side, side)), HERO_ON_COLOR if hero_on else HERO_OFF_COLOR, true)
	draw_rect(Rect2(top_left, Vector2(side, side)), HERO_FRAME_COLOR, false, 1.0)

# Top left corner of the map grid, centred inside view_area.
func _origin() -> Vector2:
	var bounds:Rect2i = _room_bounds()
	var tile:float = tile_size()
	var map_size:Vector2 = Vector2(bounds.size) * tile
	var origin:Vector2 = view_area.position + (view_area.size - map_size) * 0.5
	return origin - Vector2(bounds.position) * tile

func _room_bounds() -> Rect2i:
	return grid_bounds(rooms, start_cell)

func _screen_visible(room_id:String, screen:Vector2i) -> bool:
	if reveal_all:
		return true
	return world != null and world.is_discovered(room_id, screen)

func _draw_room(room:Dictionary, origin:Vector2) -> void:
	var room_id:String = str(room.get("id", ""))
	var screens:Vector2i = room.get("screens", Vector2i.ONE)
	var cell:Vector2i = room.get("map", Vector2i.ZERO)
	var tile:float = tile_size()
	var room_pos:Vector2 = origin + Vector2(cell) * tile
	var fill:Color = SAVE_COLOR if bool(room.get("save", false)) else ROOM_COLOR
	var any_visible:bool = false
	for sy:int in screens.y:
		for sx:int in screens.x:
			if not _screen_visible(room_id, Vector2i(sx, sy)):
				continue
			any_visible = true
			draw_rect(Rect2(room_pos + Vector2(sx, sy) * tile, Vector2(tile, tile)), fill, true)
	if not any_visible:
		return
	# The outline of the whole room, with a gap where it opens into the next
	# one. Exits carry the wall they belong to, so a two screen wide room
	# still gets a single opening.
	var size:Vector2 = Vector2(screens) * tile
	var exits:Array = room.get("exits", [])
	_draw_wall(room_pos, size, "north", exits)
	_draw_wall(room_pos, size, "south", exits)
	_draw_wall(room_pos, size, "west", exits)
	_draw_wall(room_pos, size, "east", exits)

func _draw_wall(pos:Vector2, size:Vector2, side:String, exits:Array) -> void:
	var is_open:bool = exits.has(side)
	var gap:float = GAP * float(zoom)
	match side:
		"north", "south":
			var y:float = pos.y if side == "north" else pos.y + size.y
			if is_open:
				var cx:float = pos.x + size.x * 0.5
				draw_line(Vector2(pos.x, y), Vector2(cx - gap * 0.5, y), WALL_COLOR, 1.0)
				draw_line(Vector2(cx + gap * 0.5, y), Vector2(pos.x + size.x, y), WALL_COLOR, 1.0)
			else:
				draw_line(Vector2(pos.x, y), Vector2(pos.x + size.x, y), WALL_COLOR, 1.0)
		"west", "east":
			var x:float = pos.x if side == "west" else pos.x + size.x
			if is_open:
				var cy:float = pos.y + size.y * 0.5
				draw_line(Vector2(x, pos.y), Vector2(x, cy - gap * 0.5), WALL_COLOR, 1.0)
				draw_line(Vector2(x, cy + gap * 0.5), Vector2(x, pos.y + size.y), WALL_COLOR, 1.0)
			else:
				draw_line(Vector2(x, pos.y), Vector2(x, pos.y + size.y), WALL_COLOR, 1.0)
