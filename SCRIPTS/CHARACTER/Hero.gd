class_name Hero_class
extends Character_class


var GOLD_collected:int = 0

# ------------------------------------------------
# Ввод с клавиатуры или джойстика
# ------------------------------------------------
func _ready() -> void:
	ANIM.Body_link = Body
	
	ANIM.ADD_Anim_Layer(_idle, 0, 1, 2.0)	  # 8 кадров/сек
	ANIM.ADD_Anim_Layer(_walk_floor, 0, 3, 18.0)
	ANIM.ADD_Anim_Layer(_walk_ladder, 0, 3, 16.0)
	ANIM.ADD_Anim_Layer(_walk_tube, 0, 3, 16.0)
	ANIM.ADD_Anim_Layer(_falling, 0, 3, 14.0)
	ANIM.ADD_Anim_Layer(_shoot, 0, 1, 10.0, true)
	ANIM.ADD_Anim_Layer(_die, 0, 7, 8.0, true)
	ANIM.ADD_Anim_Layer(_winner, 0, 3, 8.0)
	
	ANIM.switch(_idle)

func _process(delta: float) -> void:
	# Считываем направления из глобальных флагов (установленных Controls_HUD)
	x_dir = G.FLAGS.RIGHT + G.FLAGS.LEFT   # -1, 0, +1
	y_dir = G.FLAGS.DOWN + G.FLAGS.UP       # -1, 0, +1

	# Если мы нажали горизонтальную клавишу – обновляем face_dir (взгляд)
	if state == STATE_FALLING:
		pass
	else:
		if x_dir != 0:
			face_dir = x_dir
			Body.scale.x = -face_dir   # зеркалируем спрайт

	# Вызываем базовый метод движения
	move(delta)

	# После движения обновляем камеру (если нужно)
	G.CAM.update_position()
