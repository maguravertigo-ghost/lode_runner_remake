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

# Footstep sounds: a walk cycle fires A when frame 0 appears and B on
# frame 2 - step, step, A-B in a loop, locked to the animation. A second
# trigger inside the same footfall window (state churn between cells, or
# two frames passing at once) is dropped, so the A-B-A-B divisions stay
# even.
var footstep_sfx:bool = false
const STEP_MIN_GAP_MS:int = 70
var last_step_ms:int = -1000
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
		var previous_frame:int = frame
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
		_fire_footsteps(previous_frame, frames_to_advance)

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
	start_frame = layer.MIN_frame
	final_frame = layer.MAX_frame
	one_shot = layer.is_one_shot
	anim_playhead = 0.0
	frame = start_frame  # или 0? Вы используете 0 всегда. Лучше start_frame.
	if Body_link != null:
		Body_link.play(_visual_animation())
		Body_link.stop()
		Body_link.set_frame_and_progress(start_frame, 0.0)
	# The starting pose is a footfall too: a walk begins with a step.
	_fire_footsteps(start_frame - 1, 1)

# Walk cycles sound once per footfall: A on frame 0, B on frame 2. The
# check follows every frame the cycle passed through, even after wraps.
func _fire_footsteps(from_frame:int, steps:int) -> void:
	if not footstep_sfx or steps <= 0 or not FOOTSTEP_SURFACES.has(active_animation):
		return
	var surface:String = FOOTSTEP_SURFACES[active_animation]
	var range_len:int = final_frame - start_frame + 1
	for step:int in range(1, steps + 1):
		var reached:int = start_frame + posmod(from_frame - start_frame + step, range_len)
		if reached == 0:
			_play_step(surface + "_A")
		elif reached == 2:
			_play_step(surface + "_B")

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

	
	
