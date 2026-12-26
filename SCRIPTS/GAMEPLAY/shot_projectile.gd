## A bullet of a gun: an 8x8 square that flies one pixel per frame.
##
## It belongs to the room it was fired in - z 950, above the tiles and the
## guards - and asks the game what it hit: a guard (freeze gun), a brick in a
## wall (door gun) or the concrete, which stops everything.
class_name ShotProjectile_class
extends Node2D

const SIZE:float = 8.0
# One pixel per frame at 60 fps, as the design asks.
const STEP_SECONDS:float = 1.0 / 60.0
# Hard stop: a bullet never flies across a whole world.
const MAX_TRAVEL:float = 420.0
# How close a guard has to be to take the bullet, in pixels.
const HIT_RADIUS:float = 12.0

var weapon:String = Weapons_class.FREEZE
var direction:Vector2i = Vector2i.RIGHT
var travelled:float = 0.0
var step_timer:float = 0.0
var tint:Color = Color.WHITE

func _ready() -> void:
	z_as_relative = false
	z_index = 950
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tint = Weapons_class.colour_of(weapon)

func _process(delta:float) -> void:
	# A paused or sliding world freezes the bullet where it is.
	if not is_instance_valid(G.GAME) or not G.GAME.gameplay_active:
		return
	step_timer += delta
	while step_timer >= STEP_SECONDS:
		step_timer -= STEP_SECONDS
		position += Vector2(direction)
		travelled += 1.0
		queue_redraw()
		if _resolve_hit():
			return
		if travelled >= MAX_TRAVEL:
			queue_free()
			return

# What the bullet is standing in now: a guard, a wall, the outside of the room
# or plain air. Returns true when the bullet is spent.
func _resolve_hit() -> bool:
	if not is_instance_valid(G.GAME) or not G.GAME.world_mode:
		queue_free()
		return true
	# A guard of the room takes the bullet.
	for value:Variant in G.GAME.BOTS_ARR:
		var bot:Variant = value
		if not is_instance_valid(bot):
			continue
		if (bot as Node2D).position.distance_to(position) <= HIT_RADIUS:
			if weapon == Weapons_class.FREEZE and bot.has_method("freeze_for"):
				bot.freeze_for(Weapons_class.FREEZE_SECONDS)
			queue_free()
			return true
	var box:float = float(G.Box_W)
	var cell:Vector2i = Vector2i(floori(position.x / box), floori(position.y / box))
	if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
		queue_free()
		return true
	if G.GAME.GRID[cell.y][cell.x] >= G.Tile.BRICKS:
		# The door gun dissolves a special block right away, and opens a way
		# through a brick wall; plain concrete stops everything.
		if weapon == Weapons_class.DOOR and G.GAME.cell_is_special(cell):
			G.GAME.dissolve_special_block(cell)
			queue_free()
			return true
		if weapon == Weapons_class.DOOR:
			G.GAME.break_wall_cell(cell)
		queue_free()
		return true
	return false

func _draw() -> void:
	var half:float = SIZE * 0.5
	draw_rect(Rect2(-half, -half, SIZE, SIZE), tint, true)
	draw_rect(Rect2(-half + 2.0, -half + 2.0, SIZE - 4.0, SIZE - 4.0), Color(1.0, 1.0, 1.0, 0.85), true)
