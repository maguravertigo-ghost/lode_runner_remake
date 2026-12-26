## The metroidvania world state: where the hero is, what he keeps between
## rooms and what the save file holds. Classic stages never touch this
## class - it exists only for the LODE RUNNER WORLD mode.
##
## Gold is the only progress: a pile collected anywhere is gone from the
## world for good, which is why the file stores the collected HOME cells
## per room instead of a plain counter (a pile a guard carried around and
## dropped somewhere else still belongs to its home cell).
class_name WorldState_class
extends RefCounted

const SAVE_VERSION:int = 1
const SAVE_DIR:String = "user://worlds"
const DEFAULT_WORLD:String = "demo"

var world:String = DEFAULT_WORLD
var room:String = ""
var at:Vector2i = Vector2i(-1, -1)
# The save room the hero wakes up in after a death.
var checkpoint_room:String = ""
var checkpoint_at:Vector2i = Vector2i(-1, -1)
var hero_gold:int = 0
var total_gold:int = 0
# room id -> {"x:y": true}
var collected:Dictionary = {}
# crystal colour -> count
var crystals:Dictionary = {}
# "room:colour" -> true (the crystal is already in its socket)
var sockets:Dictionary = {}
# "room:target" -> true (buttons and doors stay open for the whole run)
var switches:Dictionary = {}
# The kit: the disintegrator from the start, the guns found in rooms. What is
# in hand is `weapon` - the hero's frames and his shot both follow it.
var weapons:Array[String] = [Weapons_class.DISINTEGRATOR]
var weapon:String = Weapons_class.DISINTEGRATOR
# room id -> true (the fog of war on the world map)
var visited:Dictionary = {}

# ---- world map (fog of war) ----
# One screen is one camera view: SCREEN_CELLS x SCREEN_CELLS cells, walls
# included. A room may span several screens; only the screens the hero has
# actually stood in are revealed on the map.
const SCREEN_CELLS:Vector2i = Vector2i(20, 11)
var discovered:Dictionary = {} # room id -> {"<cx>:<cy>": true}
# A sandbox run (the editor testing a room) keeps everything in memory.
var no_save:bool = false
var total_screens:int = 0

static func save_path_for(world_name:String) -> String:
	return SAVE_DIR + "/" + world_name + "/save_1.json"

static func has_save_for(world_name:String) -> bool:
	return FileAccess.file_exists(save_path_for(world_name))

func save_path() -> String:
	return save_path_for(world)

func has_save() -> bool:
	return FileAccess.file_exists(save_path())

# A brand-new playthrough: nothing collected, nothing opened.
func begin_new(world_name:String, start_room:String, start_at:Vector2i) -> void:
	world = world_name
	room = start_room
	at = start_at
	checkpoint_room = start_room
	checkpoint_at = start_at
	hero_gold = 0
	collected.clear()
	crystals.clear()
	sockets.clear()
	switches.clear()
	weapons = [Weapons_class.DISINTEGRATOR]
	weapon = Weapons_class.DISINTEGRATOR
	visited.clear()
	visited[start_room] = true
	discovered.clear()

static func cell_key(cell:Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]

func is_collected(room_id:String, cell:Vector2i) -> bool:
	if not collected.has(room_id):
		return false
	return (collected[room_id] as Dictionary).has(cell_key(cell))

func collect(room_id:String, cell:Vector2i) -> void:
	var key:String = cell_key(cell)
	if is_collected(room_id, cell):
		return
	if not collected.has(room_id):
		collected[room_id] = {}
	(collected[room_id] as Dictionary)[key] = true
	hero_gold = mini(hero_gold + 1, maxi(total_gold, hero_gold + 1))

func gold_left() -> int:
	return maxi(total_gold - hero_gold, 0)

func is_finished() -> bool:
	return total_gold > 0 and hero_gold >= total_gold

func crystal_count(colour:String) -> int:
	return int(crystals.get(colour, 0))

func add_crystal(colour:String) -> void:
	crystals[colour] = crystal_count(colour) + 1

func has_weapon(id:String) -> bool:
	return weapons.has(id)

func add_weapon(id:String) -> bool:
	if not Weapons_class.is_known(id) or weapons.has(id):
		return false
	weapons.append(id)
	return true

func equip(id:String) -> bool:
	if not weapons.has(id):
		return false
	weapon = id
	return true

func socket_key(room_id:String, colour:String) -> String:
	return room_id + ":" + colour

func has_socket(room_id:String, colour:String) -> bool:
	return sockets.has(socket_key(room_id, colour))

func socket_colour_available(colour:String) -> bool:
	return crystal_count(colour) > 0

func use_crystal(room_id:String, colour:String) -> bool:
	if not socket_colour_available(colour) or has_socket(room_id, colour):
		return false
	crystals[colour] = crystal_count(colour) - 1
	sockets[socket_key(room_id, colour)] = true
	return true

func switch_key(room_id:String, target:String) -> String:
	return room_id + ":" + target

func is_switch_on(room_id:String, target:String) -> bool:
	return switches.has(switch_key(room_id, target))

func set_switch(room_id:String, target:String) -> void:
	switches[switch_key(room_id, target)] = true

# ---------------- world map ----------------

# Returns the screen that holds the cell (room local coordinates).
static func screen_of(cell:Vector2i) -> Vector2i:
	return Vector2i(
		floori(float(cell.x) / float(SCREEN_CELLS.x)),
		floori(float(cell.y) / float(SCREEN_CELLS.y)))

# "demo/room_03" -> "ROOM 03" for the HUD lines and the map legend.
static func short_room(room_id:String) -> String:
	var part:String = room_id.get_file()
	if part == "":
		return "?"
	return part.to_upper().replace("_", " ")

static func screen_key(screen:Vector2i) -> String:
	return str(screen.x) + ":" + str(screen.y)

# How many screens a room of this size occupies: a 20x11 room is one screen,
# a 40x22 room is four.
static func screens_of_room(size_cells:Vector2i) -> Vector2i:
	return Vector2i(
		maxi(1, ceili(float(size_cells.x) / float(SCREEN_CELLS.x))),
		maxi(1, ceili(float(size_cells.y) / float(SCREEN_CELLS.y))))

func is_discovered(room_id:String, screen:Vector2i) -> bool:
	var folder:Variant = discovered.get(room_id, null)
	if not folder is Dictionary:
		return false
	return (folder as Dictionary).has(screen_key(screen))

# Reveals one screen. Returns true when it was new - that is when the map
# percentage grew.
func discover(room_id:String, screen:Vector2i) -> bool:
	if room_id == "":
		return false
	if is_discovered(room_id, screen):
		return false
	if not discovered.get(room_id, null) is Dictionary:
		discovered[room_id] = {}
	(discovered[room_id] as Dictionary)[screen_key(screen)] = true
	return true

func discovered_screens() -> int:
	var count:int = 0
	for key:Variant in discovered.keys():
		var folder:Variant = discovered[key]
		if folder is Dictionary:
			count += (folder as Dictionary).size()
	return count

func map_percent() -> int:
	if total_screens <= 0:
		return 0
	return clampi(roundi(float(discovered_screens()) * 100.0 / float(total_screens)), 0, 100)

# ---------------- save file ----------------

func write_save() -> bool:
	if no_save:
		# Editor sandbox: the run must not touch the real progress.
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR + "/" + world))
	var data:Dictionary = {
		"version": SAVE_VERSION,
		"world": world,
		"room": room,
		"at": [at.x, at.y],
		"checkpoint_room": checkpoint_room,
		"checkpoint_at": [checkpoint_at.x, checkpoint_at.y],
		"hero_gold": hero_gold,
		"total_gold": total_gold,
		"collected": _collected_to_json(),
		"crystals": crystals.duplicate(),
		"sockets": sockets.duplicate(),
		"switches": switches.duplicate(),
		"weapons": weapons,
		"weapon": weapon,
		"visited": visited.duplicate(),
		"discovered": discovered.duplicate(),
		"total_screens": total_screens,
	}
	var file:FileAccess = FileAccess.open(save_path(), FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the world save: " + save_path())
		return false
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	return true

func load_save() -> bool:
	var path:String = save_path()
	if not FileAccess.file_exists(path):
		return false
	var file:FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed:Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return false
	var data:Dictionary = parsed
	if int(data.get("version", 0)) > SAVE_VERSION:
		return false
	world = str(data.get("world", DEFAULT_WORLD))
	room = str(data.get("room", ""))
	at = cell_from_array(data.get("at", []), Vector2i(-1, -1))
	checkpoint_room = str(data.get("checkpoint_room", room))
	checkpoint_at = cell_from_array(data.get("checkpoint_at", []), at)
	hero_gold = int(data.get("hero_gold", 0))
	total_gold = int(data.get("total_gold", hero_gold))
	collected = _collected_from_json(data.get("collected", {}))
	crystals = _dictionary_of_ints(data.get("crystals", {}))
	sockets = _dictionary_of_true(data.get("sockets", {}))
	switches = _dictionary_of_true(data.get("switches", {}))
	weapons = _weapons_from_json(data.get("weapons", []))
	weapon = str(data.get("weapon", Weapons_class.DISINTEGRATOR))
	if not weapons.has(weapon):
		weapon = weapons[0] if weapons.size() > 0 else Weapons_class.DISINTEGRATOR
	visited = _dictionary_of_true(data.get("visited", {}))
	if visited.is_empty() and room != "":
		visited[room] = true
	discovered = _discovered_from_json(data.get("discovered", {}))
	total_screens = int(data.get("total_screens", 0))
	return room != ""

# The checkpoint room/cell a death returns to; falls back to the first
# room of the world when nothing was ever saved.
# Only known ids survive a hand-edited file, and the base kit is always there.
func _weapons_from_json(value:Variant) -> Array[String]:
	var result:Array[String] = []
	if value is Array:
		for entry:Variant in (value as Array):
			var id:String = str(entry)
			if Weapons_class.is_known(id) and not result.has(id):
				result.append(id)
	if not result.has(Weapons_class.DISINTEGRATOR):
		result.push_front(Weapons_class.DISINTEGRATOR)
	return result

func checkpoint() -> Array:
	if checkpoint_room != "":
		return [checkpoint_room, checkpoint_at]
	return [room, at]

static func cell_from_array(value:Variant, fallback:Vector2i = Vector2i.ZERO) -> Vector2i:
	if value is Array and (value as Array).size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return fallback

# {"demo/room_01": {"0:0": true, "1:0": true}, ...}
func _discovered_from_json(value:Variant) -> Dictionary:
	var result:Dictionary = {}
	if not value is Dictionary:
		return result
	var source:Dictionary = value
	for room_key:Variant in source.keys():
		var folder:Variant = source[room_key]
		if not folder is Dictionary:
			continue
		var kept:Dictionary = {}
		for screen_key_value:Variant in (folder as Dictionary).keys():
			if bool((folder as Dictionary)[screen_key_value]):
				kept[str(screen_key_value)] = true
		if not kept.is_empty():
			result[str(room_key)] = kept
	return result

func _collected_to_json() -> Dictionary:
	var out:Dictionary = {}
	for room_id:String in collected:
		var cells:Array = []
		var keys:Array = (collected[room_id] as Dictionary).keys()
		for key:String in keys:
			var parts:PackedStringArray = key.split(":")
			if parts.size() == 2:
				cells.append([int(parts[0]), int(parts[1])])
		out[room_id] = cells
	return out

func _collected_from_json(value:Variant) -> Dictionary:
	var out:Dictionary = {}
	if not value is Dictionary:
		return out
	for room_id:String in (value as Dictionary):
		var cells:Dictionary = {}
		var list:Variant = (value as Dictionary)[room_id]
		if list is Array:
			for cell:Variant in (list as Array):
				var point:Vector2i = cell_from_array(cell, Vector2i(-1, -1))
				if point.x >= 0 and point.y >= 0:
					cells[cell_key(point)] = true
		out[room_id] = cells
	return out

func _dictionary_of_ints(value:Variant) -> Dictionary:
	var out:Dictionary = {}
	if not value is Dictionary:
		return out
	for key:String in (value as Dictionary):
		out[key] = int((value as Dictionary)[key])
	return out

func _dictionary_of_true(value:Variant) -> Dictionary:
	var out:Dictionary = {}
	if not value is Dictionary:
		return out
	for key:String in (value as Dictionary):
		if bool((value as Dictionary)[key]):
			out[key] = true
	return out
