# Run with: godot --headless --path . --script res://tests/level_library_test.gd
extends SceneTree

var failures:int = 0

func check(condition:bool, message:String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var library:LevelLibrary = LevelLibrary.new()
	library.refresh()
	for number:int in [1, 2, 3]:
		var bundled:Dictionary = library.load_level(number)
		check(not bundled.is_empty(), "Bundled level %d must load" % number)
		var image:Image = Image.new()
		if image.load("res://ASSETS/STAGE_ORIGINS/lvl_%d.png" % number) != OK:
			push_error("Could not load reference screenshot %d" % number)
			failures += 1
			continue
		var scanned:Dictionary = library.scan_image(image)
		check(not scanned.is_empty(), "Screenshot %d must scan successfully" % number)
		if not scanned.is_empty() and not bundled.is_empty():
			check(scanned.tiles == bundled.tiles, "Screenshot %d must match its shipped level" % number)
			check(library.valid_level(scanned), "Scanned level %d must validate" % number)
		if number == 2 and not scanned.is_empty():
			check(scanned.tiles[3][26] == G.Tile.PIT, "The T-marked transparent brick must import as a false brick (PIT)")
	var blank:Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	blank.fill(Color.BLACK)
	check(library.scan_image(blank).is_empty(), "A screenshot with no hero or exit must be rejected")
	var invalid:Dictionary = {"version": 2, "width": 1, "height": 1, "tiles": [[999]]}
	check(not library.valid_level(invalid), "An invalid tile must be rejected")
	# An image can have hidden pieces in different columns. The scanner must
	# retain all of them, not collapse them to one vertical marker.
	var reference:Image = Image.new()
	if reference.load("res://ASSETS/STAGE_ORIGINS/lvl_1.png") == OK:
		var multi:Image = Image.create(48, 32, false, Image.FORMAT_RGBA8)
		multi.fill(Color.BLACK)
		multi.blit_rect(reference, Rect2i(10 * 16, 12 * 16, 16, 16), Vector2i(0, 16))
		multi.blit_rect(reference, Rect2i(18 * 16, 0, 16, 16), Vector2i(0, 0))
		multi.blit_rect(reference, Rect2i(18 * 16, 0, 16, 16), Vector2i(32, 0))
		var multiple:Dictionary = library.scan_image(multi)
		check(not multiple.is_empty(), "Multiple hidden columns must be accepted")
		if not multiple.is_empty():
			check(multiple.tiles[0][0] == G.Tile.WIN_LADDER and multiple.tiles[0][2] == G.Tile.WIN_LADDER, "Every hidden rung must be preserved")
	var legacy:Dictionary = {"version": 1, "width": 2, "height": 3, "tiles": [[-1, -1], [-1, -1], [6, 9]]}
	var upgraded:Dictionary = library.upgrade_legacy(legacy)
	check(upgraded.tiles[0][1] == 9 and upgraded.tiles[1][1] == 9 and legacy.tiles[0][1] == -1, "Legacy single-marker levels should retain their old vertical behavior")
	check(library.level_numbers.has(1) and library.level_numbers.has(2) and library.level_numbers.has(3), "Three levels must be discoverable")
	if library.level_numbers == [1, 2, 3]:
		check(library.next_level(1) == 2 and library.next_level(2) == 3 and library.next_level(3) == 1, "Levels must wrap around")
	# A stale user cache must never shadow the bundled level files: the
	# cache may hold scans from importers without false-brick support.
	var bundled_one:Dictionary = library.load_level(1)
	var stale_path:String = LevelLibrary.CACHE_DIR + "/lvl_1.lvl"
	var saved:String = FileAccess.get_file_as_string(stale_path) if FileAccess.file_exists(stale_path) else ""
	var writer:FileAccess = FileAccess.open(stale_path, FileAccess.WRITE)
	check(writer != null, "The user cache must be writable")
	if writer != null:
		writer.store_string(JSON.stringify({"version": 2, "width": 2, "height": 1, "tiles": [[6, 9]]}))
		writer.close()
	var fresh:LevelLibrary = LevelLibrary.new()
	var priority:Dictionary = fresh.load_level(1)
	check(not priority.is_empty() and priority.tiles == bundled_one.tiles, "Bundled level must win over a stale user cache")
	if saved.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stale_path))
	else:
		writer = FileAccess.open(stale_path, FileAccess.WRITE)
		if writer != null:
			writer.store_string(saved)
			writer.close()
	if failures == 0:
		print("Level library tests passed")
	quit(1 if failures else 0)
