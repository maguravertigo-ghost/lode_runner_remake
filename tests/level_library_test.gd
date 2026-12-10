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
	var blank:Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	blank.fill(Color.BLACK)
	check(library.scan_image(blank).is_empty(), "A screenshot with no hero or exit must be rejected")
	var invalid:Dictionary = {"version": 1, "width": 1, "height": 1, "tiles": [[999]]}
	check(not library.valid_level(invalid), "An invalid tile must be rejected")
	check(library.level_numbers.has(1) and library.level_numbers.has(2) and library.level_numbers.has(3), "Three levels must be discoverable")
	if library.level_numbers == [1, 2, 3]:
		check(library.next_level(1) == 2 and library.next_level(2) == 3 and library.next_level(3) == 1, "Levels must wrap around")
	if failures == 0:
		print("Level library tests passed")
	quit(1 if failures else 0)
