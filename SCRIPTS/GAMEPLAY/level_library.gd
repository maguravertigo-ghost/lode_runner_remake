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
