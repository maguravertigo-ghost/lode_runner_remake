## World map of the metroidvania mode, drawn the way the design sketch says:
## every room is a tile of 8x8 pixels per screen, a room without special
## purpose is a grey square, a save room is yellow, the walls are white lines
## and an exit is a two pixel gap in the middle of its wall. Only the screens
## the hero has actually stood in are drawn - everything else stays fog, so
## the map fills up as the world is explored.
##
## The same view is meant for the world editor later: it can reveal the whole
## world and draw a cursor over the room grid.
class_name WorldMapView_class
extends Control

const TILE:int = 8
const GAP:float = 2.0
const ROOM_COLOR:Color = Color(0.55, 0.55, 0.55)
const SAVE_COLOR:Color = Color(0.95, 0.82, 0.25)
const WALL_COLOR:Color = Color(0.95, 0.95, 0.95)
const FOG_COLOR:Color = Color(0.07, 0.07, 0.09, 0.75)
const CURSOR_COLOR:Color = Color(1.0, 1.0, 1.0)
const SCREEN_LABEL_COLOR:Color = Color(0.85, 0.85, 0.85)

# From LevelLibrary.world_map_rooms(): id, name, map, screens, exits, save.
var rooms:Array = []
var world:WorldState_class = null
var reveal_all:bool = false
var show_cursor:bool = false
var cursor:Vector2i = Vector2i.ZERO
# Where the map is painted inside this control (the pause menu keeps the tab
# bar above it free).
var view_area:Rect2 = Rect2(0.0, 22.0, 320.0, 128.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func refresh(map_rooms:Array, state:WorldState_class, reveal:bool) -> void:
	rooms = map_rooms
	world = state
	reveal_all = reveal
	queue_redraw()

func set_cursor(cell:Vector2i) -> void:
	if cursor == cell:
		return
	cursor = cell
	queue_redraw()

# The grid cell under a point of this control, or (-1,-1) outside the map.
func cursor_from_position(point:Vector2) -> Vector2i:
	var origin:Vector2 = _origin()
	var cell:Vector2i = Vector2i(floori((point.x - origin.x) / float(TILE)), floori((point.y - origin.y) / float(TILE)))
	return cell

func _draw() -> void:
	draw_rect(view_area, FOG_COLOR, true)
	if rooms.is_empty():
		return
	var origin:Vector2 = _origin()
	for room_value:Variant in rooms:
		if room_value is Dictionary:
			_draw_room(room_value, origin)
	if show_cursor:
		var cursor_pos:Vector2 = origin + Vector2(cursor) * float(TILE)
		draw_rect(Rect2(cursor_pos, Vector2(TILE, TILE)), CURSOR_COLOR, false, 1.0)

# Top left corner of the map grid, centred inside view_area.
func _origin() -> Vector2:
	var bounds:Rect2i = _room_bounds()
	var map_size:Vector2 = Vector2(bounds.size) * float(TILE)
	var origin:Vector2 = view_area.position + (view_area.size - map_size) * 0.5
	return origin - Vector2(bounds.position) * float(TILE)

func _room_bounds() -> Rect2i:
	var min_cell:Vector2i = Vector2i(4096, 4096)
	var max_cell:Vector2i = Vector2i(-4096, -4096)
	var found:bool = false
	for room_value:Variant in rooms:
		if not room_value is Dictionary:
			continue
		var room:Dictionary = room_value
		var cell:Vector2i = room.get("map", Vector2i.ZERO)
		var screens:Vector2i = room.get("screens", Vector2i.ONE)
		min_cell = Vector2i(mini(min_cell.x, cell.x), mini(min_cell.y, cell.y))
		max_cell = Vector2i(maxi(max_cell.x, cell.x + screens.x), maxi(max_cell.y, cell.y + screens.y))
		found = true
	if not found:
		return Rect2i(0, 0, 1, 1)
	return Rect2i(min_cell, max_cell - min_cell)

func _screen_visible(room_id:String, screen:Vector2i) -> bool:
	if reveal_all:
		return true
	return world != null and world.is_discovered(room_id, screen)

func _draw_room(room:Dictionary, origin:Vector2) -> void:
	var room_id:String = str(room.get("id", ""))
	var screens:Vector2i = room.get("screens", Vector2i.ONE)
	var cell:Vector2i = room.get("map", Vector2i.ZERO)
	var room_pos:Vector2 = origin + Vector2(cell) * float(TILE)
	var fill:Color = SAVE_COLOR if bool(room.get("save", false)) else ROOM_COLOR
	var any_visible:bool = false
	for sy:int in screens.y:
		for sx:int in screens.x:
			if not _screen_visible(room_id, Vector2i(sx, sy)):
				continue
			any_visible = true
			draw_rect(Rect2(room_pos + Vector2(sx * TILE, sy * TILE), Vector2(TILE, TILE)), fill, true)
	if not any_visible:
		return
	# The outline of the whole room, with a gap where it opens into the next
	# one. Exits carry the wall they belong to, so a two screen wide room
	# still gets a single opening.
	var size:Vector2 = Vector2(screens) * float(TILE)
	var exits:Array = room.get("exits", [])
	_draw_wall(room_pos, size, "north", exits)
	_draw_wall(room_pos, size, "south", exits)
	_draw_wall(room_pos, size, "west", exits)
	_draw_wall(room_pos, size, "east", exits)

func _draw_wall(pos:Vector2, size:Vector2, side:String, exits:Array) -> void:
	var is_open:bool = exits.has(side)
	match side:
		"north", "south":
			var y:float = pos.y if side == "north" else pos.y + size.y
			if is_open:
				var cx:float = pos.x + size.x * 0.5
				draw_line(Vector2(pos.x, y), Vector2(cx - GAP * 0.5, y), WALL_COLOR, 1.0)
				draw_line(Vector2(cx + GAP * 0.5, y), Vector2(pos.x + size.x, y), WALL_COLOR, 1.0)
			else:
				draw_line(Vector2(pos.x, y), Vector2(pos.x + size.x, y), WALL_COLOR, 1.0)
		"west", "east":
			var x:float = pos.x if side == "west" else pos.x + size.x
			if is_open:
				var cy:float = pos.y + size.y * 0.5
				draw_line(Vector2(x, pos.y), Vector2(x, cy - GAP * 0.5), WALL_COLOR, 1.0)
				draw_line(Vector2(x, cy + GAP * 0.5), Vector2(x, pos.y + size.y), WALL_COLOR, 1.0)
			else:
				draw_line(Vector2(x, pos.y), Vector2(x, pos.y + size.y), WALL_COLOR, 1.0)
