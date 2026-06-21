## Class to animate Body
class_name Animation_class
extends Object

# params~
var Layers:Dictionary = {}

var Body_link:AnimatedSprite2D

var one_shot:bool = false

var frame:float = G.ROUND_ZERO:
	set(value):
		if value != frame:
			frame = value
			Body_link.frame = frame
			#prints("Body_link.frame = ", Body_link.frame)
	get:
		return frame

var start_frame:int = G.ROUND_ZERO
var final_frame:int = G.ROUND_ZERO

var temp_anim_speed:float = G.ROUND_ZERO
var anim_speed:float = G.ROUND_ZERO

var anim_playhead:float = 0

var anim_step:float = 1.0 # const

# methods~
func process() -> void:
	# frame loop: from start to final : step = anim_speed
	if anim_speed > G.ROUND_ZERO: # in case of - 1 frame (ed) animation~
		anim_playhead += anim_speed # move playhead 
		if anim_playhead > anim_step: # frame is full~ proceed~    {
			anim_playhead = G.ROUND_ZERO - anim_speed # place playhead before frame ~?  
			frame += anim_step # go to next frame~ 
			if frame > final_frame: # animation ~ ends~ 
				if one_shot:
					anim_speed = G.ROUND_ZERO
					frame = final_frame
				else:
					frame = start_frame #animation loop~ 
		
		

func ADD_Anim_Layer(param_anim_name:StringName, MIN_frame:float, MAX_frame:float, base_anim_speed:float, is_one_shot:bool = false) -> void:
	var new_Anim_Layer:Animation_Layer_class = Animation_Layer_class.new()
	new_Anim_Layer.anim_name = param_anim_name
	new_Anim_Layer.MIN_frame = MIN_frame
	new_Anim_Layer.MAX_frame = MAX_frame
	new_Anim_Layer.base_anim_speed = base_anim_speed
	new_Anim_Layer.is_one_shot = is_one_shot
	
	Layers[param_anim_name] = new_Anim_Layer

func switch(param_anim_name: StringName) -> void:
	if not Layers.has(param_anim_name):
		push_error("Animation not found: ", param_anim_name)
		return
	
	# Если анимация та же, просто обновляем скорость, но не сбрасываем кадр
	if param_anim_name == Body_link.animation:
		var layer = Layers[param_anim_name]
		anim_speed = layer.base_anim_speed
		# Не меняем frame, start_frame, final_frame, one_shot, anim_playhead
		return
	
	var layer = Layers[param_anim_name]
	anim_speed = layer.base_anim_speed
	start_frame = layer.MIN_frame
	final_frame = layer.MAX_frame
	one_shot = layer.is_one_shot
	anim_playhead = 0.0
	frame = start_frame  # или 0? Вы используете 0 всегда. Лучше start_frame.
	Body_link.play(param_anim_name)
	Body_link.stop()
	Body_link.set_frame_and_progress(start_frame, 0.0)

func pause() -> void:
	temp_anim_speed = anim_speed
	anim_speed = G.ROUND_ZERO
	
	
	
	
