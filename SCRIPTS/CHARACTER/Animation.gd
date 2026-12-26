## Class to animate Body
class_name Animation_class
extends Object

# params~
var Layers:Dictionary = {}

var Body_link:AnimatedSprite2D
# Keep the logical animation separate from its optional visual variant.
var active_animation:StringName = &""
var visual_suffix:String = ""

var one_shot:bool = false

var frame:int = 0:
	set(value):
		if value != frame:
			frame = value
			if Body_link != null:
				Body_link.frame = frame
			#prints("Body_link.frame = ", Body_link.frame)
	get:
		return frame

var start_frame:int = 0
var final_frame:int = 0

var temp_anim_speed:float = 0
var base_anim_speed:float = 0
var anim_speed:float = 0

var anim_playhead:float = 0

var anim_step:float = 1.0 # const

# Footstep sounds fire like synth keys on an even time grid: A, rest, B,
# rest - one footfall every two animation frames (frame 0 = A, frame 2 =
# B). The grid runs on time, so uneven frame deltas cannot wobble the
# intervals, and the gap guard drops extra triggers from state churn so
# key spam cannot stack sounds.
var footstep_sfx:bool = false
const STEP_MIN_GAP_MS:int = 70
var last_step_ms:int = -1000
var step_grid:float = 0.0
var step_side:int = 0
const FOOTSTEP_SURFACES:Dictionary = {
	&"walk_floor": "step",
	&"walk_ladder": "ladder",
	&"walk_tube": "tube_walk",
}

var anim_time:float = 0.0   # накопленное время в секундах

# methods~
func process(delta: float) -> void:
	if anim_speed == 0.0:
		return
	# Накопление времени
	anim_time += delta * anim_speed   # anim_speed = кадров в секунду
	# Сколько целых кадров прошло?
	var frames_to_advance = floor(anim_time)
	if frames_to_advance > 0:
		frame += frames_to_advance
		anim_time -= frames_to_advance   # сохраняем остаток
		# Проверка границ
		if frame > final_frame:
			if one_shot:
				frame = final_frame
				anim_speed = 0.0
			else:
				# Зацикливание: остаток от разницы, чтобы не терять кадры
				var range_len = final_frame - start_frame + 1
				frame = start_frame + (frame - start_frame) % range_len
	_process_footsteps(delta)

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
		push_error("Animation not found: " + str(param_anim_name))
		return
	
	# Если анимация та же, просто обновляем скорость, но не сбрасываем кадр
	if param_anim_name == active_animation:
		var layer = Layers[param_anim_name]
		anim_speed = layer.base_anim_speed
		# Не меняем frame, start_frame, final_frame, one_shot, anim_playhead
		return
	
	var layer = Layers[param_anim_name]
	active_animation = param_anim_name
	base_anim_speed = layer.base_anim_speed
	anim_speed = base_anim_speed
	temp_anim_speed = anim_speed # store at start
	# The layers keep their bounds as floats; the frame counter is an int.
	start_frame = int(layer.MIN_frame)
	final_frame = int(layer.MAX_frame)
	one_shot = layer.is_one_shot
	anim_playhead = 0.0
	frame = start_frame  # или 0? Вы используете 0 всегда. Лучше start_frame.
	if Body_link != null:
		Body_link.play(_visual_animation())
		Body_link.stop()
		Body_link.set_frame_and_progress(start_frame, 0.0)
	# The starting pose is a footfall too: A right away, then the grid.
	step_grid = 0.0
	step_side = 0
	if footstep_sfx and FOOTSTEP_SURFACES.has(active_animation):
		_play_step(FOOTSTEP_SURFACES[active_animation] + "_A")
		step_side = 1

# Even footfall grid: one trigger every two animation frames, A and B
# alternating - equal intervals no matter how uneven the frame deltas
# are. Skips while the animation is paused or has no step surface.
func _process_footsteps(delta:float) -> void:
	if not footstep_sfx or anim_speed <= 0.0 or not FOOTSTEP_SURFACES.has(active_animation):
		return
	var interval:float = 2.0 / anim_speed
	step_grid += delta
	while step_grid >= interval:
		step_grid -= interval
		_play_step(FOOTSTEP_SURFACES[active_animation] + ("_A" if step_side == 0 else "_B"))
		step_side = 1 - step_side

func _play_step(sound_name:String) -> void:
	var now:int = Time.get_ticks_msec()
	if now - last_step_ms < STEP_MIN_GAP_MS:
		return
	last_step_ms = now
	if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.music):
		G.GAME.music.play_sfx(sound_name)

func _visual_animation() -> StringName:
	var variant:StringName = StringName(str(active_animation) + visual_suffix)
	if visual_suffix != "" and Body_link.sprite_frames.has_animation(variant):
		return variant
	return active_animation

func set_visual_suffix(suffix:String) -> void:
	if visual_suffix == suffix:
		return
	visual_suffix = suffix
	if active_animation == &"" or Body_link == null:
		return
	var variant:StringName = _visual_animation()
	if Body_link.animation != variant:
		# AnimatedSprite2D resets its frame when changing animation. Restore the
		# custom controller's frame without changing its timer or pause state.
		Body_link.animation = variant
		Body_link.set_frame_and_progress(frame, 0.0)

func pause() -> void:
	temp_anim_speed = anim_speed
	anim_speed = 0

func resume() -> void:
	anim_speed = base_anim_speed # temp_anim_speed

	
	
