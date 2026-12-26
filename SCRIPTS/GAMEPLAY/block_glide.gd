## A special block on its way.
##
## The beam guns do not teleport a block: they drag it, one pixel at a time, so
## one cell takes SLIDE_SECONDS. While it travels the tile leaves the map - the
## grid keeps the block solid where it started - and this node draws it, in the
## tile's own picture plus the yellow tint that marks it as special.
class_name BlockGlide_class
extends Node2D

const SLIDE_SECONDS:float = 2.0
const TINT:Color = Color(1.0, 0.84, 0.20, 0.38)
const EDGE:Color = Color(1.0, 0.84, 0.20, 0.75)

var from_cell:Vector2i = Vector2i.ZERO
var to_cell:Vector2i = Vector2i.ZERO
var tile:int = 5
var special:bool = false
var progress:float = 0.0
var finished:bool = false
# The block travels only while the beam holds it: let go and it slides back.
var dragging:bool = false
var cancelled:bool = false
var texture:Texture2D = null
var region:Rect2 = Rect2()

func _ready() -> void:
	z_as_relative = false
	# Over the tiles and their tint, under the hero and the beam.
	z_index = 885
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func setup(from:Vector2i, to:Vector2i, tile_value:int, is_special:bool) -> void:
	from_cell = from
	to_cell = to
	tile = tile_value
	special = is_special
	# The tile's own picture: the travelling block has to look like a map tile.
	if is_instance_valid(G.GAME) and G.GAME.Stage_TILES != null:
		var tile_set:TileSet = G.GAME.Stage_TILES.tile_set
		if tile_set != null:
			var source:TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
			if source != null:
				texture = source.texture
				region = source.get_tile_texture_region(Vector2i(tile_value, 0))

func _process(delta:float) -> void:
	# Paused or turning a doorway: the block holds its place.
	if finished or cancelled or (is_instance_valid(G.GAME) and not G.GAME.gameplay_active):
		return
	var step:float = delta / SLIDE_SECONDS
	if dragging:
		progress = minf(progress + step, 1.0)
		if progress >= 1.0:
			finished = true
	else:
		# No beam, no dragging: the block goes back to where it started.
		progress = maxf(progress - step, 0.0)
		if progress <= 0.0:
			cancelled = true
	queue_redraw()

# Where the block is right now, in room pixels (its top left corner).
func current_top_left() -> Vector2:
	var box:float = float(G.Box_W)
	return Vector2(from_cell).lerp(Vector2(to_cell), progress) * box

# The edge the beam touches: the side the block is being dragged from.
func near_edge(direction:int) -> Vector2:
	var box:float = float(G.Box_W)
	var top_left:Vector2 = current_top_left()
	var x:float = top_left.x if direction > 0 else top_left.x + box
	return Vector2(x, top_left.y + box * 0.5)

func _draw() -> void:
	var box:float = float(G.Box_W)
	var top_left:Vector2 = current_top_left()
	if texture != null and region.size.x > 0.0:
		draw_texture_rect_region(texture, Rect2(top_left, Vector2(box, box)), region)
	else:
		draw_rect(Rect2(top_left, Vector2(box, box)), Color(0.55, 0.55, 0.55), true)
	if special:
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), TINT, true)
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), EDGE, false, 1.0)
