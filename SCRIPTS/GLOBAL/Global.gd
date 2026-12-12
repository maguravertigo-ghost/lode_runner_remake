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

static func get_cell_value(param_index_vec:Vector2i) -> int:
	#var atlas_coord:Vector2i = G.GAME.Stage_TILES.get_cell_atlas_coords(param_index_vec)
	#var cell_value:int = atlas_coord.x
	
	var cell_value:int = GAME.GRID[param_index_vec.y][param_index_vec.x]
	
	return cell_value

static func cell_value_to_String(param_cell_value:int) -> String:
	if param_cell_value == G.N_ONE:
		return "EMPTY_CELL"
	return GAME.Tile_names[param_cell_value]
