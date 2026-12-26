## The beam of the magnetic and pushing guns.
##
## The ray leaves the hero in the direction he holds and walks cell by cell:
## the first concrete block it meets is the one it works. While the button is
## held the beam blinks fast through green, white, red and blue, and every
## MOVING_SECONDS it shoves the block one cell - away from the hero (pushing
## gun) or towards him (magnetic gun) - if that cell is free. With no block in
## the line the beam runs to the edge of the room and only the dot at its end
## pulses.
class_name PullBeam_class
extends Node2D

const PULL:int = -1
const PUSH:int = 1

const BLINK_SECONDS:float = 0.06
const SHIFT_SECONDS:float = 0.18
const COLOURS:Array[Color] = [
	Color(0.45, 1.0, 0.55),
	Color(1.0, 1.0, 1.0),
	Color(1.0, 0.35, 0.35),
	Color(0.45, 0.70, 1.0),
]
const DOT_RADIUS:float = 2.0

var weapon:String = Weapons_class.MAGNETIC
var direction:Vector2i = Vector2i.RIGHT
var mode:int = PULL
var blink_timer:float = 0.0
var blink_index:int = 0
var shift_timer:float = 0.0
var pulse:float = 0.0
# Where the ray stopped this frame: a block cell, or the last free cell.
var target_cell:Vector2i = Vector2i(-1, -1)
var target_block:bool = false

func _ready() -> void:
	z_as_relative = false
	# Over the tiles, under the hero and the bullets.
	z_index = 930
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func setup(new_weapon:String, new_direction:Vector2i) -> void:
	weapon = new_weapon
	direction = new_direction
	mode = PULL if weapon == Weapons_class.MAGNETIC else PUSH

func _process(delta:float) -> void:
	# Paused, or a doorway slide: the ray keeps its place and does nothing.
	if not is_instance_valid(G.GAME) or not G.GAME.gameplay_active:
		return
	blink_timer += delta
	pulse += delta
	if blink_timer >= BLINK_SECONDS:
		blink_timer = 0.0
		blink_index = (blink_index + 1) % COLOURS.size()
	_find_target()
	shift_timer += delta
	if shift_timer >= SHIFT_SECONDS:
		shift_timer = 0.0
		_work_block()
	queue_redraw()

# The ray: walk the cells of the line until the first block or the room's
# edge. The hero's own cell never counts, so a block right next to him works.
func _find_target() -> void:
	target_cell = Vector2i(-1, -1)
	target_block = false
	if not is_instance_valid(G.GAME) or not is_instance_valid(G.Player):
		return
	var hero_cell:Vector2i = Vector2i(G.Player.xi, G.Player.yi)
	if direction == Vector2i.ZERO:
		return
	var cell:Vector2i = hero_cell + direction
	for _step:int in maxi(G.Columns, G.Rows):
		if cell.x < 0 or cell.y < 0 or cell.x >= G.Columns or cell.y >= G.Rows:
			return
		target_cell = cell
		if G.GAME.GRID[cell.y][cell.x] >= G.Tile.BRICKS:
			target_block = true
			return
		cell += direction

func _work_block() -> void:
	if not target_block or target_cell.x < 0:
		return
	var to_cell:Vector2i = target_cell + direction * mode
	if G.GAME.move_wall_cell(target_cell, to_cell):
		target_cell = to_cell
		G.GAME.music.play_sfx("step_B", 0)
		_find_target()

func _draw() -> void:
	if not is_instance_valid(G.Player) or direction == Vector2i.ZERO:
		return
	var colour:Color = COLOURS[blink_index]
	var start:Vector2 = G.Player.position - position
	var finish:Vector2 = start + Vector2(direction) * 400.0
	if target_cell.x >= 0:
		var box:float = float(G.Box_W)
		var centre:Vector2 = Vector2(target_cell) * box + Vector2(box, box) * 0.5
		finish = centre - position
	draw_line(start, finish, colour, 1.0)
	# The head of the beam pulses; on a block it sits in the middle of it.
	var dot:float = DOT_RADIUS + (1.0 if fmod(pulse, 0.24) < 0.12 else 0.0)
	draw_rect(Rect2(finish - Vector2(dot, dot), Vector2(dot, dot) * 2.0), Color(1.0, 1.0, 1.0, 0.9), true)
	draw_rect(Rect2(finish - Vector2(dot, dot), Vector2(dot, dot) * 2.0), colour, false, 1.0)
