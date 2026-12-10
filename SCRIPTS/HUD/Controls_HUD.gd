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
var pause_text:PixelFont


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	All_Buttons_ARR.push_back(Left_PAD)
	All_Buttons_ARR.push_back(Right_PAD)
	All_Buttons_ARR.push_back(Up_PAD)
	All_Buttons_ARR.push_back(Down_PAD)
	All_Buttons_ARR.push_back(Left_ACTION)
	All_Buttons_ARR.push_back(Right_ACTION)
	
	G.FLAGS = FLAGS_class.new()
	All_States_ARR = Character_class.States.keys()
	
	Hide_ALL_Buttons()
	var version_label:Label = Label.new()
	version_label.name = "VersionLabel"
	version_label.text = "v0.2.25-dev | G: pause | C: paths | N: gold | H: select"
	VBOX_Container.add_child(version_label)
	
	G.GAME.Debug_Window.visible = false
	# This is a sibling of the scrolling camera, so the message remains
	# centered in the visible game window rather than in world coordinates.
	pause_text = PixelFont.new()
	pause_text.name = "PauseText"
	pause_text.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pause_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_text.z_as_relative = false
	pause_text.z_index = 4090
	pause_text.char_size = Vector2(10, 10)
	pause_text.spacing = -1
	pause_text.scale_factor = 1.0
	G.GAME.Game_Window.add_child(pause_text)
	pause_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_text.set_text("PAUSE", Color.WHITE)
	pause_text.hide()

func _process(_delta: float) -> void:
	# G is the START button: on the menu / game-over screen it confirms
	# instead of pausing.
	if G.GAME.gameplay_active and not G.GAME.menu_active and not is_instance_valid(G.GAME.game_over_screen) and Input.is_action_just_pressed("pause_game"):
		get_tree().paused = not get_tree().paused
		pause_text.visible = get_tree().paused
	# Keep releases and presses in sync even while the game is paused.
	G.FLAGS.LEFT = -1 if Input.is_action_pressed("left") else 0
	G.FLAGS.RIGHT = 1 if Input.is_action_pressed("right") else 0
	G.FLAGS.UP = -1 if Input.is_action_pressed("up") else 0
	G.FLAGS.DOWN = 1 if Input.is_action_pressed("down") else 0
	G.FLAGS.ACTION_LEFT = -1 if Input.is_action_pressed("shoot_left") else 0
	G.FLAGS.ACTION_RIGHT = 1 if Input.is_action_pressed("shoot_right") else 0
	if get_tree().paused:
		return
	# debug CAM~
	if Input.is_action_just_released("debug_CAM"):
		G.CAM.Debug_draw_grid = !G.CAM.Debug_draw_grid
	# debug window~
	if Input.is_action_just_released("debug_hero"):
		G.GAME.Debug_Window.visible = !G.GAME.Debug_Window.visible
	# SELECT button (H): self-destruct when stuck in an inescapable cell.
	if G.GAME.gameplay_active and Input.is_action_just_pressed("select"):
		G.GAME.begin_hero_death()
	# debug Gold~
	if G.GAME.gameplay_active and Input.is_action_just_released("debug_gold"):
		var new_Gold_pos_index:Vector2i = Vector2i.ZERO
		new_Gold_pos_index.x = G.Player.xi
		new_Gold_pos_index.y = G.Player.yi - 1
		
		if new_Gold_pos_index.y >= 0:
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
	
	
	VBOX_Container.get_child(0).text = "x: " + str(G.Observe_Target.x)#+" / y: " + str(G.Observe_Target.y)
	VBOX_Container.get_child(1).text = "y: " + str(G.Observe_Target.y)#+" / y: " + str(G.Observe_Target.y)
	VBOX_Container.get_child(2).text = "x_offset: " + str(G.Observe_Target.x_offset)
	VBOX_Container.get_child(3).text = "y_offset: " + str(G.Observe_Target.y_offset)
	VBOX_Container.get_child(4).text = "xi: " + str(G.Observe_Target.xi)
	VBOX_Container.get_child(5).text = "yi: " + str(G.Observe_Target.yi)
	VBOX_Container.get_child(6).text = "cell: " + str(G.Observe_Target.current_cell_value)
	VBOX_Container.get_child(7).text = "state: " + All_States_ARR[G.Observe_Target.state]
	VBOX_Container.get_child(8).text = "anim: " + G.Observe_Target.Body.animation
	VBOX_Container.get_child(9).text = "frame: " + str(G.Observe_Target.Body.frame)
	VBOX_Container.get_child(10).text = "anim speed: " + str(G.Observe_Target.ANIM.anim_speed)
	VBOX_Container.get_child(11).text = "delay w/t/i: " + str(G.Observe_Target.walk_to_idle_delay)
	VBOX_Container.get_child(12).text = "shot_delay: " + str(G.Player.shot_delay)
	VBOX_Container.get_child(13).text = "after_shot_delay: " + str(G.Player.after_shot_delay)
	
	# additional check~
	var cursor_coord_vec:Vector2 = G.CAM.get_local_mouse_position()
	var tr_indexes_vec:Vector2i = (cursor_coord_vec / 16 as Vector2i)
	
	tr_indexes_vec.x = clampi(tr_indexes_vec.x, 0, G.Columns - 1)
	tr_indexes_vec.y = clampi(tr_indexes_vec.y, 0, G.Rows - 1)
	
	var tr_cell_val:int = G.GAME.GRID[tr_indexes_vec.y][tr_indexes_vec.x]
	var str_name:String
	if tr_cell_val < 0:
		str_name = "EMPTY_CELL"
	else:
		str_name = G.GAME.Tile_names[tr_cell_val]
	var gold_cell_val:int = 0
	if tr_indexes_vec.y > 0:
		gold_cell_val = G.GAME.GOLD_GRID[tr_indexes_vec.y - 1][tr_indexes_vec.x]
	VBOX_Container.get_child(14).text = str(tr_indexes_vec) + " / tile: " + str_name + " / G: " + str(gold_cell_val)
	
	#VBOX_Container.get_child(12).text = "CAM: " + str(G.CAM.position) + " / offset: " +  str(Vector2(G.CAM.x_offset, G.CAM.y_offset))
	#VBOX_Container.get_child(13).text = "hW,hH: " + str(Vector2(G.CAM.hW, G.CAM.hH))
	#VBOX_Container.get_child(14).text = "zone: " + str(G.CAM.L_shelf) + "," + str(G.CAM.T_shelf) + "," + str(G.CAM.R_shelf) + "," + str(G.CAM.B_shelf)
	

func Hide_ALL_Buttons() -> void:
	for Pad_Button_link:TextureRect in All_Buttons_ARR:
		Pad_Button_link.self_modulate.a = MIN
	
	for FLAG:int in G.FLAGS.All_FLAGS:
		FLAG = G.ZERO
