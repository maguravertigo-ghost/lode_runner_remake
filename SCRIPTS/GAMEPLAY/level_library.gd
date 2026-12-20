# The shipped .lvl files work without source screenshots. Missing files may be
# imported from 16px NES screenshots and cached in user://levels/.
class_name LevelLibrary
extends RefCounted

const LEVEL_DIR:String = "res://LEVELS"
const SOURCE_DIR:String = "res://ASSETS/STAGE_ORIGINS"
const CACHE_DIR:String = "user://levels"
# v3 = level-editor saves. They override the bundled map of the same
# number (older importer scans are v1/v2 and still lose to the bundle).
const VERSION:int = 3
const BUNDLE_MAX_VERSION:int = 2
const CELL_SIZE:int = 16
const UNKNOWN_TILE:int = -2
# Screenshot cells are identified by four probe pixels - (7,2), (7,11),
# (2,8) and (13,8) of every 16px cell. Every tile of the reference sheet
# PROBE_SOURCE (the game tiles redrawn in the screenshot palette, one
# 16x16 tile per G.Tile id) gives its colours at those points; a cell with
# the same four colours is that tile. A brick with a black T cutout is the
# "transparent" (false) brick - passable like air - and is PIT (tile 1);
# a plain brick differs at the (7,2)/(7,11) probes.
const PROBE_POINTS:Array = [Vector2i(7, 2), Vector2i(7, 11), Vector2i(2, 8), Vector2i(13, 8)]
const PROBE_SOURCE:String = SOURCE_DIR + "/tiles_to_search.png"
var probe_tiles:Array = []
var cache:Dictionary = {}
var level_numbers:Array[int] = []

func refresh() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	var candidates:Dictionary = {}
	collect_numbers(LEVEL_DIR, ".lvl", candidates)
	collect_numbers(CACHE_DIR, ".lvl", candidates)
	collect_numbers(SOURCE_DIR, ".png", candidates)
	var numbers:Array = candidates.keys()
	numbers.sort()
	level_numbers.clear()
	for number:int in numbers:
		if not load_level(number).is_empty():
			level_numbers.append(number)

func collect_numbers(directory:String, suffix:String, out:Dictionary) -> void:
	for filename:String in DirAccess.get_files_at(directory):
		if not filename.begins_with("lvl_") or not filename.ends_with(suffix):
			continue
		var value:String = filename.substr(4, filename.length() - 4 - suffix.length())
		if value.is_valid_int() and int(value) > 0:
			out[int(value)] = true

func load_level(number:int) -> Dictionary:
	if cache.has(number):
		return cache[number]
	# Precedence: an editor save (v3) in the cache overrides the bundled
	# map; older importer scans (v1/v2) may still sit in the cache and
	# must not shadow the fixed bundle data - those only fill numbers the
	# bundle lacks.
	var bundled:Dictionary = {}
	var cached:Dictionary = {}
	for directory:String in [LEVEL_DIR, CACHE_DIR]:
		var path:String = directory + "/lvl_%d.lvl" % number
		if not FileAccess.file_exists(path):
			continue
		var file:FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			push_warning("Could not read level: " + path)
			continue
		var data:Variant = JSON.parse_string(file.get_as_text())
		if not valid_level(data):
			push_warning("Invalid level file: " + path)
			continue
		if int(data.get("version", 0)) == 1:
			# v1 stored only the bottom marker; its old renderer filled the
			# clear column upwards. Preserve that behavior without the image.
			data = upgrade_legacy(data)
		if directory == CACHE_DIR:
			cached = data
		else:
			bundled = data
	var picked:Dictionary = {}
	if not cached.is_empty() and int(cached.get("version", 0)) >= VERSION:
		picked = cached
	elif not bundled.is_empty():
		picked = bundled
	elif not cached.is_empty():
		picked = cached
	if not picked.is_empty():
		cache[number] = picked
		return picked
	var source:String = SOURCE_DIR + "/lvl_%d.png" % number
	var image:Image = Image.new()
	if image.load(source) != OK:
		# Exported projects may contain only Godot's imported texture.
		if not ResourceLoader.exists(source):
			push_warning("Missing level image: " + source)
			return {}
		var texture:Texture2D = load(source) as Texture2D
		if texture == null:
			push_warning("Cannot load level image: " + source)
			return {}
		image = texture.get_image()
	var data:Dictionary = scan_image(image)
	if data.is_empty():
		push_warning("Cannot import level screenshot: " + source)
		return {}
	var target:String = CACHE_DIR + "/lvl_%d.lvl" % number
	var output:FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if output == null:
		push_warning("Could not save imported level: " + target)
		return {}
	output.store_string(JSON.stringify(data, "  "))
	cache[number] = data
	return data

func valid_level(data:Variant) -> bool:
	if not data is Dictionary:
		return false
	var version:int = int(data.get("version", 0))
	if version < 1 or version > VERSION:
		return false
	var width:int = int(data.get("width", 0))
	var height:int = int(data.get("height", 0))
	var rows:Variant = data.get("tiles", null)
	if width < 1 or height < 1 or width > 200 or height > 200 or not rows is Array or rows.size() != height:
		return false
	var heroes:int = 0
	var exits:int = 0
	for row:Variant in rows:
		if not row is Array or row.size() != width:
			return false
		for value:Variant in row:
			if not (value is int or value is float) or float(value) != float(int(value)):
				return false
			var tile:int = int(value)
			if tile not in [G.EMPTY_CELL, G.Tile.PIT, G.Tile.TUBE, G.Tile.LADDER, G.Tile.BRICKS, G.Tile.SOLID, G.Tile.HERO, G.Tile.BOT, G.Tile.GOLD, G.Tile.WIN_LADDER]:
				return false
			if tile == G.Tile.HERO:
				heroes += 1
			elif tile == G.Tile.WIN_LADDER:
				exits += 1
	return heroes == 1 and exits >= 1

func upgrade_legacy(old:Dictionary) -> Dictionary:
	var data:Dictionary = old.duplicate(true)
	var rows:Array = data.tiles
	for y:int in int(data.height):
		for x:int in int(data.width):
			if int(rows[y][x]) != G.Tile.WIN_LADDER:
				continue
			for row:int in range(y - 1, -1, -1):
				var tile:int = int(rows[row][x])
				if tile == G.EMPTY_CELL:
					rows[row][x] = G.Tile.WIN_LADDER
				elif tile != G.Tile.LADDER and tile != G.Tile.WIN_LADDER and tile != G.Tile.TUBE:
					break
				elif tile == G.Tile.TUBE:
					rows[row][x] = G.Tile.WIN_LADDER
	data.version = BUNDLE_MAX_VERSION
	return data

func scan_image(image:Image) -> Dictionary:
	if image == null or image.is_empty() or image.get_width() % CELL_SIZE != 0 or image.get_height() % CELL_SIZE != 0:
		return {}
	var width:int = image.get_width() / CELL_SIZE
	var height:int = image.get_height() / CELL_SIZE
	if width < 1 or height < 1 or width > 200 or height > 200:
		return {}
	if not load_probe_tiles():
		return {}
	var rows:Array = []
	for y:int in height:
		var row:Array[int] = []
		for x:int in width:
			var tile:int = probe_tile_at(image, x, y)
			if tile == UNKNOWN_TILE:
				push_warning("Unknown screenshot tile at " + str(Vector2i(x, y)))
				return {}
			row.append(tile)
		rows.append(row)
	# Auto-imports are fill-ins, not editor saves: keep them at
	# BUNDLE_MAX_VERSION so a stale scan can never shadow the bundled
	# maps (the cache only overrides the bundle at VERSION or newer).
	var data:Dictionary = {"version": BUNDLE_MAX_VERSION, "width": width, "height": height, "tiles": rows}
	return data if valid_level(data) else {}

# The reference sheet holds one 16px tile per G.Tile id in the screenshot
# palette. Exported projects may contain only Godot's imported texture.
func load_probe_tiles() -> bool:
	if not probe_tiles.is_empty():
		return true
	var image:Image = Image.new()
	if image.load(PROBE_SOURCE) != OK:
		if not ResourceLoader.exists(PROBE_SOURCE):
			push_warning("Missing tile reference: " + PROBE_SOURCE)
			return false
		var texture:Texture2D = load(PROBE_SOURCE) as Texture2D
		if texture == null:
			push_warning("Cannot load tile reference: " + PROBE_SOURCE)
			return false
		image = texture.get_image()
	var count:int = G.Tile.WIN_LADDER + 1
	var stride:int = image.get_width() / count
	if stride < CELL_SIZE or image.get_height() < CELL_SIZE or image.get_width() % count != 0:
		push_warning("Bad tile reference: " + PROBE_SOURCE)
		return false
	probe_tiles = []
	for tile:int in range(count):
		var colours:Array[int] = []
		for point:Vector2i in PROBE_POINTS:
			colours.append(image.get_pixel(tile * stride + point.x, point.y).to_rgba32() >> 8)
		probe_tiles.append(colours)
	return true

# Match the four probe colours of a cell against every reference tile.
func probe_tile_at(image:Image, cell_x:int, cell_y:int) -> int:
	var base_x:int = cell_x * CELL_SIZE
	var base_y:int = cell_y * CELL_SIZE
	var colours:Array[int] = []
	for point:Vector2i in PROBE_POINTS:
		colours.append(image.get_pixel(base_x + point.x, base_y + point.y).to_rgba32() >> 8)
	for tile:int in range(probe_tiles.size()):
		var hit:bool = true
		for index:int in range(PROBE_POINTS.size()):
			if probe_tiles[tile][index] != colours[index]:
				hit = false
				break
		if hit:
			# Tile 0 is the all-black void: empty and trap cells share its
			# colours, and .lvl files store empty as EMPTY_CELL.
			return G.EMPTY_CELL if tile == G.Tile.TRAP else tile
	return UNKNOWN_TILE

func next_level(current:int) -> int:
	if level_numbers.is_empty():
		return current
	var index:int = level_numbers.find(current)
	return level_numbers[0] if index < 0 else level_numbers[(index + 1) % level_numbers.size()]

# ---- level editor support ----

# The next auto number for NEW STAGE: one past the highest known level.
func next_free_number() -> int:
	refresh()
	var highest:int = 0
	for number:int in level_numbers:
		highest = maxi(highest, number)
	for number:int in cache:
		highest = maxi(highest, int(number))
	return highest + 1

# A blank map in the .lvl shape: one hero slot is up to the player to place.
func empty_level() -> Dictionary:
	var rows:Array = []
	for row:int in 14:
		var line:Array = []
		line.resize(28)
		line.fill(G.EMPTY_CELL)
		rows.append(line)
	return {"version": VERSION, "width": 28, "height": 14, "tiles": rows}

# Write the level to the user cache as an editor save (v3).
func save_level(number:int, data:Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	var out:Dictionary = data.duplicate(true)
	out["version"] = VERSION
	var file:FileAccess = FileAccess.open(CACHE_DIR + "/lvl_%d.lvl" % number, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(out))
	file.close()
	cache[number] = out
	return true

# Editor-side load: the saved work in progress may be incomplete (no hero
# or no exit yet), so only the shape is validated. Same override
# precedence as load_level: an editor save wins over the bundle.
func load_level_any(number:int) -> Dictionary:
	if cache.has(number):
		var hit:Dictionary = cache[number]
		if int(hit.get("version", 0)) >= VERSION:
			return hit
	var bundled:Dictionary = {}
	var cached:Dictionary = {}
	for directory:String in [LEVEL_DIR, CACHE_DIR]:
		var path:String = directory + "/lvl_%d.lvl" % number
		if not FileAccess.file_exists(path):
			continue
		var file:FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var data:Variant = JSON.parse_string(file.get_as_text())
		if not valid_level(data):
			# Version 2 cache scans that fail the playable check (or bundle
			# files without a hero) still matter to the editor - accept any
			# shape-valid map here.
			if not valid_shape(data):
				continue
		if int(data.get("version", 0)) == 1:
			data = upgrade_legacy(data)
		if directory == CACHE_DIR:
			cached = data
		else:
			bundled = data
	if not cached.is_empty() and int(cached.get("version", 0)) >= VERSION:
		return cached
	if not bundled.is_empty():
		return bundled
	return cached

# Dimensions and tile values only - no hero/exit requirements.
func valid_shape(data:Variant) -> bool:
	if not data is Dictionary:
		return false
	var version:int = int(data.get("version", 0))
	if version < 1 or version > VERSION:
		return false
	var width:int = int(data.get("width", 0))
	var height:int = int(data.get("height", 0))
	var rows:Variant = data.get("tiles", null)
	if width < 1 or height < 1 or width > 200 or height > 200 or not rows is Array or rows.size() != height:
		return false
	for row:Variant in rows:
		if not row is Array or row.size() != width:
			return false
		for value:Variant in row:
			if not (value is int or value is float) or float(value) != float(int(value)):
				return false
			var tile:int = int(value)
			if tile != G.EMPTY_CELL and tile not in [G.Tile.PIT, G.Tile.TUBE, G.Tile.LADDER, G.Tile.BRICKS, G.Tile.SOLID, G.Tile.HERO, G.Tile.BOT, G.Tile.GOLD, G.Tile.WIN_LADDER]:
				return false
	return true

# ---- LODE RUNNER WORLD (metroidvania mode) ----
#
# World rooms live in LEVELS/WORLD/<world>/<file>.lvl and carry extra
# metadata (rect, exits, objects, map cell) on top of the usual tiles. The
# editor writes its work in progress to user://worlds/<world>/, which
# overrides the bundled room of the same id - exactly like the stage cache
# overrides a bundled stage.

const WORLD_DIR:String = "res://LEVELS/WORLD"
const WORLD_CACHE:String = "user://worlds"

func world_names() -> Array[String]:
	var names:Array[String] = []
	for directory:String in [WORLD_DIR, WORLD_CACHE]:
		var folder:DirAccess = DirAccess.open(directory)
		if folder == null:
			continue
		folder.list_dir_begin()
		var entry:String = folder.get_next()
		while entry != "":
			if folder.current_is_dir() and not entry.begins_with(".") and not names.has(entry):
				names.append(entry)
			entry = folder.get_next()
		folder.list_dir_end()
	names.sort()
	return names

# Room ids are "<world>/<file>" - the file name without the extension.
func world_room_ids(world_name:String) -> Array[String]:
	var ids:Array[String] = []
	for directory:String in [WORLD_DIR, WORLD_CACHE]:
		var path:String = directory + "/" + world_name
		var folder:DirAccess = DirAccess.open(path)
		if folder == null:
			continue
		folder.list_dir_begin()
		var entry:String = folder.get_next()
		while entry != "":
			if not folder.current_is_dir() and entry.ends_with(".lvl"):
				var room_id:String = world_name + "/" + entry.get_basename()
				if not ids.has(room_id):
					ids.append(room_id)
			entry = folder.get_next()
		folder.list_dir_end()
	ids.sort()
	return ids

func world_room_paths(room_id:String) -> Array[String]:
	var parts:PackedStringArray = room_id.split("/")
	if parts.size() != 2:
		return []
	var world_name:String = parts[0]
	var file_name:String = parts[1]
	return [WORLD_DIR + "/" + world_name + "/" + file_name + ".lvl",
		WORLD_CACHE + "/" + world_name + "/" + file_name + ".lvl"]

# The bundled room first, the editor's work in progress last: the cache
# wins, exactly like an editor save wins over a bundled stage.
func load_world_room(room_id:String) -> Dictionary:
	var picked:Dictionary = {}
	for path:String in world_room_paths(room_id):
		if not FileAccess.file_exists(path):
			continue
		var file:FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var data:Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if valid_shape(data):
			picked = data
	return picked

func save_world_room(room_id:String, data:Dictionary) -> bool:
	var paths:Array[String] = world_room_paths(room_id)
	if paths.is_empty():
		return false
	var target:String = paths[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target.get_base_dir()))
	var file:FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	cache[target] = data
	return true

func world_meta_path(world_name:String) -> String:
	return WORLD_DIR + "/" + world_name + "/world.json"

func load_world_meta(world_name:String) -> Dictionary:
	var meta:Dictionary = {}
	for path:String in [world_meta_path(world_name), WORLD_CACHE + "/" + world_name + "/world.json"]:
		if not FileAccess.file_exists(path):
			continue
		var file:FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var data:Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if data is Dictionary:
			meta = data
	return meta

# The room the hero starts in and the cell inside it. world.json decides;
# without it the first room of the world and its HERO marker are used.
func world_start(world_name:String) -> Dictionary:
	var meta:Dictionary = load_world_meta(world_name)
	var room:String = ""
	var at:Vector2i = Vector2i(-1, -1)
	var start:Variant = meta.get("start", null)
	if start is Dictionary:
		room = str((start as Dictionary).get("room", ""))
		var raw:Variant = (start as Dictionary).get("at", null)
		if raw is Array and (raw as Array).size() >= 2:
			at = Vector2i(int(raw[0]), int(raw[1]))
	if room == "" or load_world_room(room).is_empty():
		var ids:Array[String] = world_room_ids(world_name)
		if ids.is_empty():
			return {}
		room = ids[0]
	if at.x < 0 or at.y < 0:
		at = hero_cell_of(load_world_room(room))
	return {"room": room, "at": at}

func hero_cell_of(data:Dictionary) -> Vector2i:
	if data.is_empty():
		return Vector2i(-1, -1)
	var rows:Variant = data.get("tiles", [])
	if not rows is Array:
		return Vector2i(-1, -1)
	for y:int in (rows as Array).size():
		var row:Variant = (rows as Array)[y]
		if not row is Array:
			continue
		for x:int in (row as Array).size():
			if int((row as Array)[x]) == G.Tile.HERO:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

# Rooms without a map cell (old files, quick tests) go into a single row so
# the map still has something to draw. Shared by the game and the editor.
static func park_map_rooms(rooms:Array) -> void:
	var next_x:int = 0
	for value:Variant in rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		var cell:Vector2i = room.get("map", Vector2i(-1, -1))
		if cell.x < 0 or cell.y < 0:
			room["map"] = Vector2i(next_x, 0)
			cell = room["map"]
		var screens:Vector2i = room.get("screens", Vector2i.ONE)
		next_x = maxi(next_x, cell.x + screens.x)

# ---------------- doors ----------------
# A door is data, not a tile: the cell the hero has to stand on, the side it
# opens to, the room behind it and the cell he lands on there. The editor
# keeps both ends of a door in sync, so a way in is also a way back ("the
# ears of the puzzle").

static func side_delta(side:String) -> Vector2i:
	match side:
		"east":
			return Vector2i(1, 0)
		"west":
			return Vector2i(-1, 0)
		"north":
			return Vector2i(0, -1)
		"south":
			return Vector2i(0, 1)
	return Vector2i.ZERO

static func opposite_side(side:String) -> String:
	match side:
		"east":
			return "west"
		"west":
			return "east"
		"north":
			return "south"
		"south":
			return "north"
	return ""

# The room that owns the map cell next to `map_cell` in this direction.
func neighbor_room(rooms:Array, map_cell:Vector2i, side:String) -> Dictionary:
	var delta:Vector2i = side_delta(side)
	if delta == Vector2i.ZERO:
		return {}
	var wanted:Vector2i = map_cell + delta
	for value:Variant in rooms:
		if not value is Dictionary:
			continue
		var room:Dictionary = value
		if (room.get("map", Vector2i(-1, -1)) as Vector2i) == wanted:
			return room
	return {}

# Where the hero stands in the target room: the opposite edge, on the same
# row (or column) as the door he left from - the rooms line up like that.
func door_entry_cell(target_data:Dictionary, side:String, from_cell:Vector2i) -> Vector2i:
	var width:int = int(target_data.get("width", WorldState_class.SCREEN_CELLS.x))
	var height:int = int(target_data.get("height", WorldState_class.SCREEN_CELLS.y))
	var inner_left:int = 1
	var inner_right:int = maxi(width - 2, 1)
	var inner_top:int = 1
	var inner_bottom:int = maxi(height - 2, 1)
	match side:
		"east":
			return Vector2i(inner_left, clampi(from_cell.y, inner_top, inner_bottom))
		"west":
			return Vector2i(inner_right, clampi(from_cell.y, inner_top, inner_bottom))
		"south":
			return Vector2i(clampi(from_cell.x, inner_left, inner_right), inner_top)
		"north":
			return Vector2i(clampi(from_cell.x, inner_left, inner_right), inner_bottom)
	return Vector2i(inner_left, inner_top)

static func door_at(data:Dictionary, cell:Vector2i) -> Dictionary:
	var exit_values:Variant = data.get("exits", [])
	if not exit_values is Array:
		return {}
	for value:Variant in (exit_values as Array):
		if not value is Dictionary:
			continue
		var doorway:Dictionary = value
		if WorldState_class.cell_from_array(doorway.get("cell", []), Vector2i(-1, -1)) == cell:
			return doorway
	return {}

# Replace (or add) the door standing on `cell`.
static func set_exit_entry(exits:Array, cell:Vector2i, side:String, to:String, at:Vector2i) -> Array:
	var kept:Array = []
	for value:Variant in exits:
		if not value is Dictionary:
			continue
		if WorldState_class.cell_from_array((value as Dictionary).get("cell", []), Vector2i(-1, -1)) == cell:
			continue
		kept.append(value)
	kept.append({"cell": [cell.x, cell.y], "side": side, "to": to, "at": [at.x, at.y]})
	return kept

static func drop_exit_entry(exits:Array, cell:Vector2i) -> Array:
	var kept:Array = []
	for value:Variant in exits:
		if not value is Dictionary:
			continue
		if WorldState_class.cell_from_array((value as Dictionary).get("cell", []), Vector2i(-1, -1)) == cell:
			continue
		kept.append(value)
	return kept

# Write only the doors of a room, leaving its tiles as they are on disk.
func write_room_exits(room_id:String, exits:Array) -> bool:
	var data:Dictionary = load_world_room(room_id)
	if data.is_empty():
		return false
	data["exits"] = exits
	return save_world_room(room_id, data)

# A fresh room for the world editor: one screen of concrete with a floor and
# the hero standing on it. Doorways, gold and guards are painted after.
func new_world_room(world_name:String, room_id:String, map_cell:Vector2i) -> Dictionary:
	var width:int = WorldState_class.SCREEN_CELLS.x
	var height:int = WorldState_class.SCREEN_CELLS.y
	var tiles:Array = []
	for row_index:int in height:
		var row:Array = []
		for column:int in width:
			var value:int = G.Tile.SOLID if (row_index == height - 1 or column == 0 or column == width - 1) else G.EMPTY_CELL
			row.append(value)
		tiles.append(row)
	tiles[height - 2][3] = G.Tile.HERO
	return {
		"version": VERSION,
		"kind": "room",
		"world": world_name,
		"id": room_id,
		"name": room_id.get_file(),
		"map": [map_cell.x, map_cell.y],
		"width": width,
		"height": height,
		"rect": [0, 0, width, height],
		"tiles": tiles,
		"exits": [],
		"objects": [],
	}

# Deletes the editor's copy of a room: the bundled file (if any) comes back.
func delete_world_room(room_id:String) -> bool:
	var paths:Array[String] = world_room_paths(room_id)
	if paths.size() < 2:
		return false
	var target:String = paths[1]
	if not FileAccess.file_exists(target):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(target)) == OK

# SET START of the world editor: the cache copy of world.json wins over the
# bundled one, so the author can move the start without touching the bundle.
func set_world_start(world_name:String, room_id:String, at:Vector2i) -> bool:
	var folder:String = WORLD_CACHE + "/" + world_name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var file:FileAccess = FileAccess.open(folder + "/world.json", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"version": 1,
		"name": world_name.to_upper(),
		"start": {"room": room_id, "at": [at.x, at.y]},
	}, "  "))
	file.close()
	return true

# How many screens (camera views) the whole world is made of: the world map
# percentage is the share of them the hero has already stood in.
func world_total_screens(world_name:String) -> int:
	var total:int = 0
	for room_id:String in world_room_ids(world_name):
		var data:Dictionary = load_world_room(room_id)
		if data.is_empty():
			continue
		var size_cells:Vector2i = Vector2i(int(data.get("width", 0)), int(data.get("height", 0)))
		var screens:Vector2i = WorldState_class.screens_of_room(size_cells)
		total += screens.x * screens.y
	return total

# Everything the world map needs to draw itself: where the room sits on the
# map grid, how many screens it covers, which sides it opens to and whether
# a save point lives inside. Rooms without a map cell keep (-1,-1) - the
# caller decides where to park them.
func world_map_rooms(world_name:String) -> Array:
	var rooms:Array = []
	for room_id:String in world_room_ids(world_name):
		var data:Dictionary = load_world_room(room_id)
		if data.is_empty():
			continue
		var size_cells:Vector2i = Vector2i(int(data.get("width", 0)), int(data.get("height", 0)))
		var exits:Array[String] = []
		var exit_values:Variant = data.get("exits", [])
		if exit_values is Array:
			for exit_value:Variant in (exit_values as Array):
				if not exit_value is Dictionary:
					continue
				var side:String = str((exit_value as Dictionary).get("side", ""))
				if side != "" and not exits.has(side):
					exits.append(side)
		var has_save:bool = false
		var object_values:Variant = data.get("objects", [])
		if object_values is Array:
			for object_value:Variant in (object_values as Array):
				if not object_value is Dictionary:
					continue
				if str((object_value as Dictionary).get("type", "")) == "save":
					has_save = true
		var map_cell:Vector2i = WorldState_class.cell_from_array(data.get("map", []), Vector2i(-1, -1))
		rooms.append({
			"id": room_id,
			"name": str(data.get("name", room_id.get_file())),
			"map": map_cell,
			"screens": WorldState_class.screens_of_room(size_cells),
			"exits": exits,
			"save": has_save,
		})
	return rooms

# Everything the hero still has to find: the gold count of a whole world is
# fixed by the room files, so the HUD can show "GOLD 12/187" from the start.
func world_total_gold(world_name:String) -> int:
	var total:int = 0
	for room_id:String in world_room_ids(world_name):
		var data:Dictionary = load_world_room(room_id)
		var rows:Variant = data.get("tiles", [])
		if not rows is Array:
			continue
		for row:Variant in (rows as Array):
			if not row is Array:
				continue
			for value:Variant in (row as Array):
				if int(value) == G.Tile.GOLD:
					total += 1
	return total
