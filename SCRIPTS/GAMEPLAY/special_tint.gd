## The special block of a metroidvania room.
##
## It is plain concrete in the tile layer - the beam guns (magnetic and
## pushing) can shove it one cell - and this layer tints it yellow so the
## author in the editor and the player in the room both see at a glance which
## blocks the beam works and which ones only stop it.
class_name SpecialTint_class
extends Node2D

const TINT:Color = Color(1.0, 0.84, 0.20, 0.38)
const EDGE:Color = Color(1.0, 0.84, 0.20, 0.75)

var cells:Array[Vector2i] = []

func _ready() -> void:
	z_as_relative = false
	# Over the tiles, under the hero and the markers.
	z_index = 880
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_cells(new_cells:Array[Vector2i]) -> void:
	cells = new_cells.duplicate()
	queue_redraw()

func _draw() -> void:
	var box:float = float(G.Box_W)
	for cell:Vector2i in cells:
		var top_left:Vector2 = Vector2(cell) * box
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), TINT, true)
		draw_rect(Rect2(top_left + Vector2(1.0, 1.0), Vector2(box - 2.0, box - 2.0)), EDGE, false, 1.0)
