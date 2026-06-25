## Objects~
class_name Object_class
extends Node2D

# params~
@export var Body:AnimatedSprite2D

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
