## Show fps~
class_name FPS_class
extends Control

@export var Output_Label:Label

func _process(delta):
	var fps = 1.0 / delta
	Output_Label.text = "FPS: %.1f" % fps
