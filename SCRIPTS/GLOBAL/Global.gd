## Global script~ contains constants
class_name G
extends Node

var link:G

static var N_ONE:int = -1
static var ZERO:int = 0
static var ONE:int = 1

static var ROUND_ZERO:int = 0.0
static var ROUND_ONE:int = 1.0

static var Columns:int = 40
static var Rows:int = 15

# Bot bodies may overlap by two pixels, while the player still stands on
# a trapped bot using the full cell as support.
const BOT_COLLISION_SIZE:int = 14

static var Box_W:int = 16
static var Box_hW:int = Box_W / 2

static var Player_SRC = preload("res://SCENES/player.tscn")
static var BOT_SRC = preload("res://SCENES/bot.tscn")
static var Object_SRC = preload("res://SCENES/object.tscn")

static var Nes_FONT_SRC = preload("res://FONT/pixel_scaled_image.png")

static var EMPTY_CELL:int = G.N_ONE
enum Tile{ TRAP, PIT, TUBE, LADDER, BRICKS, SOLID, HERO, BOT, GOLD, WIN_LADDER }

static var FLAGS:FLAGS_class
static var GAME:Game_class

static var CAM:CAMERA_class
static var Player:Hero_class
static var Observe_Target:Character_class

func _init() -> void:
	link = self

func _ready() -> void:
	# Window behaviour is enforced in code: fit the game by height and
	# letterbox wider screens with absolute black bars. Godot editor saves
	# rewrite project.godot and can drop these keys - the code keeps the
	# look stable no matter what the file says.
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 1))
	# Pixel-perfect 2D: snap canvas transforms to whole pixels so tile
	# quads never leave hairline cracks at non-integer window scales (the
	# fullscreen glitch between bricks). The project setting is read at
	# startup; the runtime call keeps it on even if project.godot is
	# rewritten by the editor. Only the transform snap is used - the
	# engine docs advise against combining it with the vertex snap.
	if RenderingServer.has_method("viewport_set_snap_2d_transforms_to_pixel"):
		RenderingServer.call("viewport_set_snap_2d_transforms_to_pixel", get_viewport().get_viewport_rid(), true)
	# The key scheme (CONTROLS): make sure every action exists even if
	# project.godot lost its [input] entries, then overlay the locally
	# saved bindings (user://key_scheme.cfg), falling back to defaults.
	for action:String in KEY_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	key_scheme_load()

# ---- Key scheme (CONTROLS): the eight rebindable game actions ----
# RESTART LEVEL is the civil menu name of the SELECT button: it
# self-destructs the hero (the dead state) and restarts the room.
const KEY_ACTIONS:Array[String] = ["left", "right", "up", "down", "shoot_left", "shoot_right", "select", "pause_game"]
const KEY_LABELS:Array[String] = ["MOVE LEFT", "MOVE RIGHT", "MOVE UP", "MOVE DOWN", "SHOOT LEFT", "SHOOT RIGHT", "RESTART LEVEL", "START BUTTON"]
const KEY_DEFAULTS:Array[int] = [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_SPACE, KEY_H, KEY_G]
const KEY_CONFIG_PATH:String = "user://key_scheme.cfg"

# Keys that must never be bound: ESC cancels menus, ALT owns the
# fullscreen combo, META is the system key, TAB is focus, F1-F12 belong
# to the OS and overlays.
static func key_is_reserved(keycode:int) -> bool:
	if keycode == 0 or keycode == KEY_ESCAPE or keycode == KEY_ALT or keycode == KEY_META or keycode == KEY_TAB:
		return true
	return keycode >= KEY_F1 and keycode <= KEY_F12

static func key_display_name(keycode:int, location:int = 0) -> String:
	if keycode == 0:
		return "-"
	var side:String = "R_" if location == 2 else "L_"
	match keycode:
		KEY_SHIFT: return side + "SHIFT"
		KEY_CTRL: return side + "CTRL"
		KEY_ALT: return side + "ALT"
		KEY_META: return side + "META"
		KEY_SPACE: return "SPACE"
		KEY_ENTER, KEY_KP_ENTER: return "ENTER"
		KEY_LEFT: return "LEFT"
		KEY_RIGHT: return "RIGHT"
		KEY_UP: return "UP"
		KEY_DOWN: return "DOWN"
		KEY_BACKSPACE: return "BACKSPACE"
		KEY_TAB: return "TAB"
		KEY_ESCAPE: return "ESC"
		KEY_HOME: return "HOME"
		KEY_END: return "END"
		KEY_PAGEUP: return "PG_UP"
		KEY_PAGEDOWN: return "PG_DN"
		KEY_INSERT: return "INSERT"
		KEY_DELETE: return "DELETE"
	return OS.get_keycode_string(keycode).to_upper()

# Current bindings of the eight actions as {action: {keycode, location}}.
static func key_scheme() -> Dictionary:
	var result:Dictionary = {}
	for index:int in KEY_ACTIONS.size():
		var action:String = KEY_ACTIONS[index]
		var keycode:int = KEY_DEFAULTS[index]
		var location:int = 0
		if InputMap.has_action(action):
			for event:InputEvent in InputMap.action_get_events(action):
				if event is InputEventKey:
					var key_event:InputEventKey = event
					keycode = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
					location = key_event.location
					break
		result[action] = {"keycode": keycode, "location": location}
	return result

static func key_scheme_apply(scheme:Dictionary) -> void:
	for action:String in KEY_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var data:Dictionary = scheme.get(action, {})
		var keycode:int = int(data.get("keycode", 0))
		if keycode == 0:
			continue
		var event:InputEventKey = InputEventKey.new()
		event.physical_keycode = keycode
		event.location = int(data.get("location", 0))
		InputMap.action_add_event(action, event)

static func key_scheme_save(scheme:Dictionary) -> void:
	var config:ConfigFile = ConfigFile.new()
	for action:String in KEY_ACTIONS:
		var data:Dictionary = scheme.get(action, {})
		config.set_value("keys", action, int(data.get("keycode", 0)))
		config.set_value("keys", action + "_loc", int(data.get("location", 0)))
	config.save(KEY_CONFIG_PATH)

static func key_scheme_load() -> void:
	var scheme:Dictionary = {}
	for index:int in KEY_ACTIONS.size():
		scheme[KEY_ACTIONS[index]] = {"keycode": KEY_DEFAULTS[index], "location": 0}
	var config:ConfigFile = ConfigFile.new()
	if config.load(KEY_CONFIG_PATH) == OK:
		for action:String in KEY_ACTIONS:
			scheme[action]["keycode"] = int(config.get_value("keys", action, scheme[action]["keycode"]))
			scheme[action]["location"] = int(config.get_value("keys", action + "_loc", 0))
	key_scheme_apply(scheme)

static func get_cell_value(param_index_vec:Vector2i) -> int:
	#var atlas_coord:Vector2i = G.GAME.Stage_TILES.get_cell_atlas_coords(param_index_vec)
	#var cell_value:int = atlas_coord.x
	
	var cell_value:int = GAME.GRID[param_index_vec.y][param_index_vec.x]
	
	return cell_value

static func cell_value_to_String(param_cell_value:int) -> String:
	if param_cell_value == G.N_ONE:
		return "EMPTY_CELL"
	return GAME.Tile_names[param_cell_value]
