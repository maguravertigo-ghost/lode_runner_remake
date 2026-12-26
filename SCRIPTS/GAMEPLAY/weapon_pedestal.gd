## The altar a gun lies on.
##
## The pickup cell is a small light show in the colour of the gun: a soft
## radial glow, a pulsing column of light two cells tall, one pixel sparks
## drifting up along a sine, and a levitating diamond - two thin outlines, one
## inside the other, spinning in 3D (its width follows the cosine), with a
## pulsing dot in the middle. When the hero takes the gun the whole thing fades
## out instead of vanishing.
class_name WeaponPedestal_class
extends Node2D

# The show has faded away completely: the pickup window opens on this, so the
# altar is gone before anything covers the room.
signal faded

const GLOW_RADIUS:float = 18.0
const COLUMN_WIDTH:float = 12.0
const COLUMN_MIN_HEIGHT:float = 24.0
const COLUMN_MAX_HEIGHT:float = 32.0
const DIAMOND_HALF_H:float = 7.0
const DIAMOND_HALF_W:float = 4.5
const SPARK_COUNT:int = 14
const SPARK_TRAVEL:float = 32.0
const FADE_SECONDS:float = 0.9

var weapon:String = Weapons_class.FREEZE
var colour:Color = Color.WHITE
var time:float = 0.0
var fade:float = 1.0
var collected:bool = false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 895
	colour = Weapons_class.colour_of(weapon)

func _process(delta:float) -> void:
	time += delta
	if collected:
		fade = maxf(fade - delta / FADE_SECONDS, 0.0)
		if fade <= 0.0:
			queue_free()
			faded.emit()
			return
	queue_redraw()

# The hero took it: the show dies down and the node removes itself.
func take() -> void:
	collected = true

func _draw() -> void:
	if fade <= 0.0:
		return
	_draw_glow()
	_draw_column()
	_draw_sparks()
	_draw_diamond()

# A soft white radial: the centre is opaque, the edge is nothing. Drawn as a
# few circles from the outside in, each one brighter than the last.
func _draw_glow() -> void:
	var steps:int = 6
	for index:int in range(steps, 0, -1):
		var part:float = float(index) / float(steps)
		var radius:float = GLOW_RADIUS * part
		var alpha:float = (1.0 - part) * 0.16 * fade
		draw_circle(Vector2.ZERO, radius, Color(1.0, 1.0, 1.0, alpha))

# The column rises from the bottom edge of the cell: it breathes in height and
# slips left and right by a pixel.
func _draw_column() -> void:
	var pulse:float = 0.5 + 0.5 * sin(time * 2.2)
	var height:float = lerpf(COLUMN_MIN_HEIGHT, COLUMN_MAX_HEIGHT, pulse)
	var bottom:float = float(G.Box_W) * 0.5
	var top:float = bottom - height
	var sides:float = 0.5 + 0.5 * sin(time * 1.7)
	var half_width:float = COLUMN_WIDTH * 0.5 * (0.6 + 0.4 * sides)
	var x_shift:float = sin(time * 3.1) * 1.5
	var alpha:float = (0.10 + 0.16 * pulse) * fade
	draw_rect(Rect2(Vector2(x_shift - half_width, top), Vector2(half_width * 2.0, height)), Color(colour.r, colour.g, colour.b, alpha), true)

# One pixel sparks, rising along a sine from the middle of the cell.
func _draw_sparks() -> void:
	var bottom:float = float(G.Box_W) * 0.5
	for index:int in SPARK_COUNT:
		var phase:float = fmod(time * 0.55 + float(index) / float(SPARK_COUNT), 1.0)
		var y:float = bottom - phase * SPARK_TRAVEL
		var x:float = sin(time * 3.0 + float(index) * 1.7) * 5.0
		var alpha:float = (1.0 - phase) * 0.9 * fade
		draw_rect(Rect2(Vector2(x, y), Vector2(1.0, 1.0)), Color(colour.r, colour.g, colour.b, alpha), true)

# The levitating diamond: two thin outlines and a pulsing core, one cell above
# the cell's middle. The width follows the cosine, so it reads as a spin.
func _draw_diamond() -> void:
	var centre:Vector2 = Vector2(0.0, -float(G.Box_W) * 0.5 + sin(time * 1.6) * 2.0)
	var spin:float = 0.20 + 0.80 * absf(cos(time * 2.2))
	var edge:Color = Color(colour.r, colour.g, colour.b, 0.95 * fade)
	_draw_rhombus(centre, DIAMOND_HALF_W * spin, DIAMOND_HALF_H, edge)
	_draw_rhombus(centre, DIAMOND_HALF_W * spin * 0.55, DIAMOND_HALF_H * 0.55, edge)
	var dot:float = 1.5 + 1.0 * (0.5 + 0.5 * sin(time * 4.0))
	draw_circle(centre, dot, Color(1.0, 1.0, 1.0, 0.9 * fade))

func _draw_rhombus(centre:Vector2, half_w:float, half_h:float, colour_edge:Color) -> void:
	var points:PackedVector2Array = PackedVector2Array([
		centre + Vector2(0.0, -half_h),
		centre + Vector2(half_w, 0.0),
		centre + Vector2(0.0, half_h),
		centre + Vector2(-half_w, 0.0),
		centre + Vector2(0.0, -half_h),
	])
	draw_polyline(points, colour_edge, 1.0)
