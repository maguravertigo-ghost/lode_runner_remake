## Placeholder art for the world objects until real sprites land: a
## blinking shape drawn in code, so the rooms can be authored and played
## today. Save points are a square with a core, crystals are diamonds in
## their colour, sockets are hollow diamonds, exits are arrows.
class_name WorldMarker_class
extends Node2D

const SIZE:float = 10.0
const BLINK_SECONDS:float = 0.6
const SAVE_COLOR:Color = Color(0.35, 1.0, 0.45)
const CRYSTAL_COLORS:Dictionary = {
	"blue": Color(0.35, 0.65, 1.0),
	"red": Color(1.0, 0.4, 0.4),
}
const SOCKET_COLOR:Color = Color(0.85, 0.85, 0.85)
const EXIT_COLOR:Color = Color(1.0, 0.9, 0.35)

var kind:String = "save"
var colour:String = ""
var alpha:float = 1.0
var blink_time:float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 900

func _process(delta:float) -> void:
	blink_time += delta
	if blink_time >= BLINK_SECONDS:
		blink_time -= BLINK_SECONDS
		alpha = 0.45 if alpha > 0.7 else 1.0
		queue_redraw()

func _draw() -> void:
	var tint:Color = _tint()
	tint.a = alpha
	var half:float = SIZE * 0.5
	match kind:
		"save":
			draw_rect(Rect2(-half, -half, SIZE, SIZE), tint, false, 1.0)
			draw_rect(Rect2(-half + 3.0, -half + 3.0, SIZE - 6.0, SIZE - 6.0), tint, true)
		"crystal":
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -half), Vector2(half, 0), Vector2(0, half), Vector2(-half, 0),
			]), tint)
		"socket":
			draw_polyline(PackedVector2Array([
				Vector2(0, -half), Vector2(half, 0), Vector2(0, half), Vector2(-half, 0), Vector2(0, -half),
			]), tint, 1.0)
		"weapon":
			# Placeholder until the pickups have art: a square with a dot.
			draw_rect(Rect2(-half, -half, SIZE, SIZE), tint, false, 1.0)
			draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), tint, true)
		_:
			draw_rect(Rect2(-half, -half, SIZE, SIZE), tint, false, 1.0)

func _tint() -> Color:
	match kind:
		"save":
			return SAVE_COLOR
		"socket":
			return SOCKET_COLOR
		"exit":
			return EXIT_COLOR
		"weapon":
			return Weapons_class.colour_of(colour)
		_:
			return CRYSTAL_COLORS.get(colour, Color.WHITE)
