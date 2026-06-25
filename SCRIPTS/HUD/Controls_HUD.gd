## on screen joypad~
class_name Controls_HUD_class
extends Panel

@export var Left_PAD:TextureRect
@export var Right_PAD:TextureRect
@export var Up_PAD:TextureRect
@export var Down_PAD:TextureRect

@export var Left_ACTION:TextureRect
@export var Right_ACTION:TextureRect

@export var VBOX_Container:VBoxContainer

var All_Buttons_ARR:Array[TextureRect] = []
var All_States_ARR:Array = []

var MIN:float = 0.55
var MAX:float = 1.0

@export var Debug_FLAGS:Label
var Debug_draw_Holes:bool = true


func _ready() -> void:
	
	All_Buttons_ARR.push_back(Left_PAD)
	All_Buttons_ARR.push_back(Right_PAD)
	All_Buttons_ARR.push_back(Up_PAD)
	All_Buttons_ARR.push_back(Down_PAD)
	All_Buttons_ARR.push_back(Left_ACTION)
	All_Buttons_ARR.push_back(Right_ACTION)
	
	G.FLAGS = FLAGS_class.new()
	All_States_ARR = Character_class.States.keys()
	
	Hide_ALL_Buttons()
	
	G.GAME.Debug_Window.visible = false # start value- hide window~

func _process(_delta: float) -> void:
	# debug window~
	if Input.is_action_just_released("debug_hero"):
		G.GAME.Debug_Window.visible = !G.GAME.Debug_Window.visible
	# debug Gold~
	if Input.is_action_just_released("debug_gold"):
		var new_Gold_pos_index:Vector2i = Vector2i.ZERO
		new_Gold_pos_index.x = G.Player.xi
		new_Gold_pos_index.y = G.Player.yi - 1
		
		G.GAME.GOLD_create(new_Gold_pos_index)
	
	# show~
	if Input.is_action_just_pressed("left"):
		Left_PAD.self_modulate.a = MAX
		G.FLAGS.LEFT = -1
	if Input.is_action_just_pressed("right"):
		Right_PAD.self_modulate.a = MAX
		G.FLAGS.RIGHT = +1
	if Input.is_action_just_pressed("up"):
		Up_PAD.self_modulate.a = MAX
		G.FLAGS.UP = -1
	if Input.is_action_just_pressed("down"):
		Down_PAD.self_modulate.a = MAX
		G.FLAGS.DOWN = +1
	if Input.is_action_just_pressed("shoot_left"):
		Left_ACTION.self_modulate.a = MAX
		G.FLAGS.ACTION_LEFT = -1
	if Input.is_action_just_pressed("shoot_right"):
		Right_ACTION.self_modulate.a = MAX
		G.FLAGS.ACTION_RIGHT = +1
	
	# hide~
	if Input.is_action_just_released("left"):
		Left_PAD.self_modulate.a = MIN
		G.FLAGS.LEFT = G.ZERO
	if Input.is_action_just_released("right"):
		Right_PAD.self_modulate.a = MIN
		G.FLAGS.RIGHT = G.ZERO
	if Input.is_action_just_released("up"):
		Up_PAD.self_modulate.a = MIN
		G.FLAGS.UP = G.ZERO
	if Input.is_action_just_released("down"):
		Down_PAD.self_modulate.a = MIN
		G.FLAGS.DOWN = G.ZERO
	if Input.is_action_just_released("shoot_left"):
		Left_ACTION.self_modulate.a = MIN
		G.FLAGS.ACTION_LEFT = G.ZERO
	if Input.is_action_just_released("shoot_right"):
		Right_ACTION.self_modulate.a = MIN
		G.FLAGS.ACTION_RIGHT = G.ZERO
	
	VBOX_Container.get_child(0).text = "x: " + str(G.Player.x)#+" / y: " + str(G.Player.y)
	VBOX_Container.get_child(1).text = "y: " + str(G.Player.y)#+" / y: " + str(G.Player.y)
	VBOX_Container.get_child(2).text = "x_offset: " + str(G.Player.x_offset)
	VBOX_Container.get_child(3).text = "y_offset: " + str(G.Player.y_offset)
	VBOX_Container.get_child(4).text = "xi: " + str(G.Player.xi)
	VBOX_Container.get_child(5).text = "yi: " + str(G.Player.yi)
	VBOX_Container.get_child(6).text = "cell: " + str(G.Player.current_cell_value)
	VBOX_Container.get_child(7).text = "state: " + All_States_ARR[G.Player.state]
	VBOX_Container.get_child(8).text = "anim: " + G.Player.Body.animation
	VBOX_Container.get_child(9).text = "frame: " + str(G.Player.Body.frame)
	VBOX_Container.get_child(10).text = "anim speed: " + str(G.Player.ANIM.anim_speed)
	VBOX_Container.get_child(11).text = "delay w/t/i: " + str(G.Player.walk_to_idle_delay)
	
	#Debug_FLAGS.text = "[ x: " + str(G.Player.x)+" / y: " + str(G.Player.y)
	#Debug_FLAGS.text += " / x_offset: " + str(G.Player.x_offset) + " / y_offset: " + str(G.Player.y_offset)
	#Debug_FLAGS.text += " / xi: " + str(G.Player.xi) + " / yi: " + str(G.Player.yi)
	#Debug_FLAGS.text += " / cell: " + G.Player.current_cell_value
	#Debug_FLAGS.text += " / state: " + Character_class.get_str_state(G.Player) + " ]"
	#Debug_FLAGS.text += "\n[ CAM: " + str(G.CAM.position) + " / offset: " +  str(Vector2(G.CAM.x_offset, G.CAM.y_offset))
	#Debug_FLAGS.text += " / hW,hH: " + str(Vector2(G.CAM.hW, G.CAM.hH)) + " ]"
	#Debug_FLAGS.text += " / zone: " + str(G.CAM.L_shelf) + "," + str(G.CAM.T_shelf) + "," + str(G.CAM.R_shelf) + "," + str(G.CAM.B_shelf) + " ]"

func Hide_ALL_Buttons() -> void:
	for Pad_Button_link:TextureRect in All_Buttons_ARR:
		Pad_Button_link.self_modulate.a = MIN
	
	for FLAG:int in G.FLAGS.All_FLAGS:
		FLAG = G.ZERO
