## Objects~
class_name Object_class
extends Node2D

# params~
@export var Body:AnimatedSprite2D


func _init(param_one_shot:bool = false) -> void:
	if param_one_shot:
		Body.animation_finished.connect(destroy_self)

func destroy_self() -> void:
	if Body.animation_finished.is_connected(destroy_self):
		Body.animation_finished.disconnect(destroy_self)
	
	queue_free()
