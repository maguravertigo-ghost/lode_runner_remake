## Objects~
class_name Object_class
extends Node2D

# params~
@export var Body:AnimatedSprite2D

# Gold piles only: the cell this pile belongs to in the room file. A guard
# may carry it around and drop it elsewhere; the world save still knows
# which pile is gone.
var gold_home:Vector2i = Vector2i(-1, -1)

signal object_destroyed

func _init(param_one_shot:bool = false) -> void:
	if param_one_shot:
		Body.animation_finished.connect(destroy_self)

func destroy_self() -> void:
	object_destroyed.emit()
	
	if object_destroyed.is_connected(G.GAME.Create_Hole_Regen_delay):
		#prints("disconnect : G.GAME.build_Bricks_in_the_floor")
		object_destroyed.disconnect(G.GAME.Create_Hole_Regen_delay)
	
	if object_destroyed.is_connected(G.GAME.Regen_Hole_in_the_floor):
		#prints("disconnect : G.GAME.Regen_Hole_in_the_flooraa d")
		object_destroyed.disconnect(G.GAME.Regen_Hole_in_the_floor)
	
	if Body.animation_finished.is_connected(destroy_self):
		Body.animation_finished.disconnect(destroy_self)
	
	queue_free()
