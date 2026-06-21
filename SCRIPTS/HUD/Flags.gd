## Key pressed container~
class_name FLAGS_class
extends Object

var LEFT:int = G.ZERO
var RIGHT:int = G.ZERO
var UP:int = G.ZERO
var DOWN:int = G.ZERO
var ACTION_LEFT:int = G.ZERO
var ACTION_RIGHT:int = G.ZERO

var All_FLAGS:Array[int] = []

func _init() -> void:
	All_FLAGS.push_back(LEFT)
	All_FLAGS.push_back(RIGHT)
	All_FLAGS.push_back(UP)
	All_FLAGS.push_back(DOWN)
	All_FLAGS.push_back(ACTION_LEFT)
	All_FLAGS.push_back(ACTION_RIGHT)
