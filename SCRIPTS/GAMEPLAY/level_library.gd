# The shipped .lvl files work without source screenshots. Missing files may be
# imported from 16px NES screenshots and cached in user://levels/.
class_name LevelLibrary
extends RefCounted

const LEVEL_DIR:String = "res://LEVELS"
const SOURCE_DIR:String = "res://ASSETS/STAGE_ORIGINS"
const CACHE_DIR:String = "user://levels"
const VERSION:int = 2
const CELL_SIZE:int = 16
const PALETTE:Dictionary = {
	0x000000: "black", 0xe46018: "orange", 0x8c1800: "dark",
	0xfc7858: "pink", 0x788084: "gray", 0xfcf8fc: "white",
	0xfcd884: "goldlight", 0xfcb800: "gold", 0xf4d0b4: "rung",
	0xfc3800: "red", 0x58f89c: "green", 0x0088fc: "blue", 0xfca048: "skin",
}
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
	for directory:String in [CACHE_DIR, LEVEL_DIR]:
		var path:String = directory + "/lvl_%d.lvl" % number
		if not FileAccess.file_exists(path):
			continue
		var file:FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			push_warning("Could not read level: " + path)
			return {}
		var data:Variant = JSON.parse_string(file.get_as_text())
		if not valid_level(data):
			push_warning("Invalid level file: " + path)
			return {}
		if int(data.get("version", 0)) == 1:
			# v1 stored only the bottom marker; its old renderer filled the
			# clear column upwards. Preserve that behavior without the image.
			data = upgrade_legacy(data)
		cache[number] = data
		return data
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
	if not data is Dictionary or int(data.get("version", 0)) not in [1, VERSION]:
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
	data.version = VERSION
	return data

func scan_image(image:Image) -> Dictionary:
	if image == null or image.is_empty() or image.get_width() % CELL_SIZE != 0 or image.get_height() % CELL_SIZE != 0:
		return {}
	var width:int = image.get_width() / CELL_SIZE
	var height:int = image.get_height() / CELL_SIZE
	if width < 1 or height < 1 or width > 200 or height > 200:
		return {}
	var rows:Array = []
	for y:int in height:
		var row:Array[int] = []
		for x:int in width:
			var counts:Dictionary = {}
			for py:int in CELL_SIZE:
				for px:int in CELL_SIZE:
					var rgb:int = image.get_pixel(x * CELL_SIZE + px, y * CELL_SIZE + py).to_rgba32() >> 8
					if not PALETTE.has(rgb):
						push_warning("Unknown screenshot colour at cell " + str(Vector2i(x, y)))
						return {}
					var key:String = PALETTE[rgb]
					counts[key] = counts.get(key, 0) + 1
			var tile:int = classify_cell(counts)
			if tile == G.Tile.BRICKS or tile == G.Tile.SOLID:
				if false_brick_at(image, x, y):
					tile = G.Tile.PIT
			if tile == -2:
				push_warning("Unknown screenshot tile at " + str(Vector2i(x, y)))
				return {}
			row.append(tile)
		rows.append(row)
	var data:Dictionary = {"version": VERSION, "width": width, "height": height, "tiles": rows}
	return data if valid_level(data) else {}

# A false brick ("transparent" brick) is brick texture with a black T
# cutout - a wide bar across the top rows and a stem below. The screenshots
# mark passable bricks this way; a plain brick has no black pixels inside.
func false_brick_at(image:Image, cell_x:int, cell_y:int) -> bool:
	var base_x:int = cell_x * CELL_SIZE
	var base_y:int = cell_y * CELL_SIZE
	for px:int in range(2, 14):
		if (image.get_pixel(base_x + px, base_y + 1).to_rgba32() >> 8) != 0x000000:
			return false
	for px:int in range(5, 11):
		if (image.get_pixel(base_x + px, base_y + 8).to_rgba32() >> 8) != 0x000000:
			return false
	return true

func classify_cell(counts:Dictionary) -> int:
	if counts.get("blue", 0) > 0:
		return G.Tile.HERO
	if counts.get("green", 0) > 0:
		return G.Tile.BOT
	if counts.get("gold", 0) > 0:
		return G.Tile.GOLD
	var orange:int = counts.get("orange", 0)
	if orange > 0:
		var dark:int = counts.get("dark", 0)
		var pink:int = counts.get("pink", 0)
		return G.Tile.SOLID if float(pink) / float(orange + dark + pink) < 0.11 else G.Tile.BRICKS
	if counts.get("gray", 0) > 0:
		var white:int = counts.get("white", 0)
		if white >= 55:
			return G.Tile.LADDER
		if white >= 35:
			return G.Tile.WIN_LADDER
		if white >= 10:
			return G.Tile.TUBE
		return -2
	return G.EMPTY_CELL if counts.get("black", 0) == CELL_SIZE * CELL_SIZE else -2

func next_level(current:int) -> int:
	if level_numbers.is_empty():
		return current
	var index:int = level_numbers.find(current)
	return level_numbers[0] if index < 0 else level_numbers[(index + 1) % level_numbers.size()]
