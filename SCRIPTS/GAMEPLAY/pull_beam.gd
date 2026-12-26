## The beam of the magnetic and pushing guns.
##
## The beam is not a bullet and it does not walk the cells: it is one straight
## segment from the muzzle of the hero to the point of contact. It goes through
## a guard as if he were not there (drawn over him, no damage) and it stops at
## the wall: the near edge of the first solid tile of its row.
##
## Two ways to live: a single shot (the node is created, blinks for a moment and
## frees itself) and the held beam (`persistent`, the hero keeps the trigger
## down and the game re-aims this node every frame). A block under a held beam
## is dragged slowly - the game draws the block and hands the beam the edge to
## touch (see BlockGlide_class and `forced_point`).
##
## The colour says whether the beam sits on something the gun works: mostly
## green on a special block, mostly red on a wall it cannot move.
class_name PullBeam_class
extends Node2D

const PULL:int = -1
const PUSH:int = 1

# How long a single shot stays on screen, in seconds.
const BEAM_SECONDS:float = 0.35
const BLINK_SECONDS:float = 0.04
const DOT_RADIUS:float = 2.0
# Mostly green: the beam found a block it can move.
const HIT_COLOURS:Array[Color] = [
	Color(0.35, 1.0, 0.45),
	Color(0.35, 1.0, 0.45),
	Color(1.0, 1.0, 1.0),
	Color(0.30, 0.95, 0.40),
]
# Mostly red: the beam hit a wall the gun does nothing to.
const MISS_COLOURS:Array[Color] = [
	Color(1.0, 0.28, 0.28),
	Color(1.0, 0.35, 0.35),
	Color(1.0, 1.0, 1.0),
	Color(0.95, 0.20, 0.20),
]

var weapon:String = Weapons_class.MAGNETIC
var direction:int = 1
var mode:int = PULL
# The muzzle point and the point of contact, in room space.
var origin:Vector2 = Vector2.ZERO
var hit_point:Vector2 = Vector2.ZERO
var hit_cell:Vector2i = Vector2i(-1, -1)
var hit_special:bool = false

# Held beams live until the game drops them; single shots time out.
var persistent:bool = false
var life:float = 0.0
var blink_timer:float = 0.0
var blink_index:int = 0
var pulse:float = 0.0

# A block on its way: the game pins the contact point to its moving edge.
var forced_hit:bool = false
var forced_point:Vector2 = Vector2.ZERO

func _ready() -> void:
	# Over the tiles and over the guards: the beam goes through them.
	z_as_relative = false
	z_index = 940
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_aim()
	queue_redraw()

func setup(new_weapon:String, muzzle:Vector2, way:int) -> void:
	weapon = new_weapon
	origin = muzzle
	direction = 1 if way >= 0 else -1
	mode = PULL if weapon == Weapons_class.MAGNETIC else PUSH
	if is_inside_tree():
		_aim()
		queue_redraw()

# Walk the row from the muzzle outwards to the first solid tile: that is the
# wall the beam stops at. Nothing else counts - a guard is not a wall.
func _aim() -> void:
	hit_special = false
	hit_cell = Vector2i(-1, -1)
	if not is_instance_valid(G.GAME):
		hit_point = origin
		return
	var box:float = float(G.Box_W)
	var row:int = clampi(int(floori(origin.y / box)), 0, G.Rows - 1)
	# The muzzle sits on the edge of the body, so it may land exactly on the
	# border between two cells; the half pixel bias makes the beam start in
	# the cell it is actually shot into.
	var column:int = int(floori((origin.x + float(direction) * 0.5) / box))
	hit_point = origin + Vector2(float(direction) * box * float(G.Columns), 0.0)
	for _step:int in G.Columns:
		if column < 0 or column >= G.Columns:
			return
		if G.GAME.GRID[row][column] >= G.Tile.BRICKS:
			hit_cell = Vector2i(column, row)
			# The near edge of that tile: the beam touches the wall, not its
			# middle.
			var edge:float = float(column) * box if direction > 0 else float(column + 1) * box
			hit_point = Vector2(edge, origin.y)
			hit_special = G.GAME.cell_is_special(hit_cell)
			return
		column += direction

func _process(delta:float) -> void:
	if is_instance_valid(G.GAME) and not G.GAME.gameplay_active:
		return
	pulse += delta
	blink_timer += delta
	if blink_timer >= BLINK_SECONDS:
		blink_timer = 0.0
		blink_index = (blink_index + 1) % HIT_COLOURS.size()
	if persistent:
		_aim()
	else:
		life += delta
		if life >= BEAM_SECONDS:
			queue_free()
			return
	queue_redraw()

func _draw() -> void:
	var palette:Array[Color] = HIT_COLOURS if hit_special else MISS_COLOURS
	var colour:Color = palette[blink_index]
	var end:Vector2 = forced_point if forced_hit else hit_point
	draw_line(origin, end, colour, 1.0)
	# The head of the beam pulses so the eye finds the contact point at once.
	var dot:float = DOT_RADIUS + (1.0 if fmod(pulse, 0.22) < 0.11 else 0.0)
	draw_rect(Rect2(end - Vector2(dot, dot), Vector2(dot, dot) * 2.0), Color(1.0, 1.0, 1.0, 0.9), true)
	draw_rect(Rect2(end - Vector2(dot, dot), Vector2(dot, dot) * 2.0), colour, false, 1.0)
