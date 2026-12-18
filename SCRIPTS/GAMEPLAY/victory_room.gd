## The congratulations room: after the final stage of the base game the
## game hands over to this scripted scene instead of the next stage intro.
##
## Nothing here touches the room grid. The floor is a private TileMapLayer
## and the hero and the guards are plain AnimatedSprite2D copies of the
## character scenes, so no AI, no physics and no camera work can break the
## choreography - the camera stands still on the fixed view below.
class_name VictoryRoom_class
extends Node2D

signal finished

# The fixed camera view: 20 x 11 cells of 16px, exactly the game window.
const VIEW:Vector2 = Vector2(320, 176)
const COLUMNS:int = 20
# The brick floor owns the last row; the characters stand on the row above.
const FLOOR_ROW:int = 10
const STAND_Y:float = 152.0
const CENTER_X:float = 160.0
const OFF_LEFT:float = -16.0
const OFF_RIGHT:float = 336.0
const TOP_START:float = -24.0
# The parade: three guards, one cell apart, exactly like the room the
# player just cleared.
const BOTS:int = 3
const BOT_GAP:float = 16.0
const RUN_SPEED:float = 96.0
const BOT_SPEED:float = 76.0
const LOOK_SECONDS:float = 3.0
const LOOK_FLIP_SECONDS:float = 0.5
const FALL_SECONDS:float = 0.5
const BLINK_SECONDS:float = 0.4
const EMPTY_ROOM_SECONDS:float = 0.8
const START_TEXT:String = "CONGRATULATIONS"
const STAGES_TEXT:String = "YOU CLEAR ALL 50 STAGES"
const CONTINUE_TEXT:String = "CONTINUE?"
# Absolute z indices: the star field flies behind everything, then the
# floor, then the characters, then the blinking text.
const Z_STARS:int = 520
const Z_FLOOR:int = 560
const Z_SPRITE:int = 600
const Z_TEXT:int = 640

var hero:AnimatedSprite2D = null
var bots:Array[AnimatedSprite2D] = []
var stars:GoldSparkles = null
var floor_layer:TileMapLayer = null
var title:PixelFont = null
var subtitle:PixelFont = null
var prompt:PixelFont = null
# Blinking headline and the head-turning pauses between the runs.
var blink_time:float = 0.0
var blinking:bool = false
var looking:bool = false
var look_timer:float = 0.0
var look_face:int = 1
var waiting_start:bool = false
var start_pressed:bool = false

func _ready() -> void:
	z_as_relative = false
	z_index = 0

func _process(delta:float) -> void:
	if blinking:
		blink_time += delta
		if blink_time >= BLINK_SECONDS:
			blink_time -= BLINK_SECONDS
			if is_instance_valid(title):
				title.visible = not title.visible
			if is_instance_valid(subtitle):
				subtitle.visible = not subtitle.visible
	if looking:
		look_timer -= delta
		if look_timer <= 0.0:
			look_timer = LOOK_FLIP_SECONDS
			look_face = -look_face
			if is_instance_valid(hero):
				_face(hero, look_face)
	if waiting_start and not start_pressed:
		# START (or ENTER) leaves the room, exactly like the stage intros.
		if Input.is_action_just_pressed("pause_game") or Input.is_action_just_pressed("ui_accept"):
			start_pressed = true

# The whole scene, from the empty room to the final CONTINUE? prompt.
func begin() -> void:
	_build()
	await get_tree().create_timer(EMPTY_ROOM_SECONDS, false).timeout
	# 1. The hero runs in from the left edge and stops dead centre.
	hero.show()
	_face(hero, 1)
	hero.play(&"walk_floor")
	await _move_to_x(hero, CENTER_X, RUN_SPEED)
	hero.play(&"idle")
	_face(hero, -1)
	# 2. Three seconds of looking around - the idle pose, turned by hand.
	await _look_around(LOOK_SECONDS)
	# 3. He runs off to the right.
	hero.play(&"walk_floor")
	_face(hero, 1)
	await _move_to_x(hero, OFF_RIGHT, RUN_SPEED)
	hero.hide()
	# 4. The guards file in from the left, one cell apart, and leave right.
	await _cross_line(OFF_LEFT, OFF_RIGHT, BOT_SPEED)
	# 5. The hero drops in from the top centre, lands and looks around.
	await _drop_in(hero)
	await _look_around(LOOK_SECONDS)
	# 6. He runs off to the left.
	hero.play(&"walk_floor")
	_face(hero, -1)
	await _move_to_x(hero, OFF_LEFT, RUN_SPEED)
	hero.hide()
	# 7. The guards come back from the right, cross the room and leave left.
	await _cross_line(OFF_RIGHT, OFF_LEFT, BOT_SPEED)
	# 8. The parade is over: the headlines go, CONTINUE? waits for START.
	_hide_text()
	_show_prompt()
	waiting_start = true
	while not start_pressed:
		await get_tree().process_frame
	waiting_start = false
	finished.emit()

# ---------------- scene assembly ----------------

func _build() -> void:
	_build_stars()
	_build_floor()
	_build_text()
	hero = _make_sprite(G.Player_SRC, &"idle")
	hero.position = Vector2(OFF_LEFT, STAND_Y)
	hero.hide()
	_face(hero, 1)
	for index:int in BOTS:
		var bot:AnimatedSprite2D = _make_sprite(G.BOT_SRC, &"walk_floor")
		bot.position = Vector2(OFF_LEFT - BOT_GAP * float(index), STAND_Y)
		bot.hide()
		_face(bot, 1)
		bots.append(bot)
	blinking = true
	blink_time = 0.0

# Same glints as the level intro, but confined to the room and drawn
# behind the floor: the stars live in this node's own coordinates.
func _build_stars() -> void:
	stars = GoldSparkles.new()
	stars.name = "VictorySparkles"
	add_child(stars)
	stars.z_as_relative = false
	stars.z_index = Z_STARS
	stars.set_starfield(true, VIEW)

func _build_floor() -> void:
	floor_layer = TileMapLayer.new()
	floor_layer.name = "VictoryFloor"
	floor_layer.tile_set = G.GAME.Stage_TILES.tile_set
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_layer.z_as_relative = false
	floor_layer.z_index = Z_FLOOR
	add_child(floor_layer)
	for column:int in COLUMNS:
		floor_layer.set_cell(Vector2i(column, FLOOR_ROW), 0, Vector2i(G.Tile.BRICKS, 0))

func _build_text() -> void:
	title = _make_label(START_TEXT, 6.0, 20.0, 2.0)
	subtitle = _make_label(STAGES_TEXT, 30.0, 10.0, 1.0)
	prompt = _make_label(CONTINUE_TEXT, 84.0, 10.0, 1.0)
	prompt.hide()

func _make_label(text:String, top:float, height:float, font_scale:float) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.char_size = Vector2(10, 10)
	label.spacing = -1
	label.horizontal_alignment = 0
	label.vertical_alignment = -1
	label.scale_factor = font_scale
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_as_relative = false
	label.z_index = Z_TEXT
	add_child(label)
	label.position = Vector2(0.0, top)
	label.size = Vector2(VIEW.x, height)
	label.set_text(text, Color.WHITE)
	return label

# A visual-only copy of a character: the sprite frames and the black
# outline material are taken from the scene, the logic node is thrown away.
func _make_sprite(scene:PackedScene, animation:StringName) -> AnimatedSprite2D:
	var template:Node = scene.instantiate()
	var body:AnimatedSprite2D = template.get_node("Body") as AnimatedSprite2D
	var frames:SpriteFrames = body.sprite_frames
	var body_material:Material = body.material
	if template is Character_class:
		(template as Character_class).ANIM.free()
	template.free()
	var sprite:AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.material = body_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_as_relative = false
	sprite.z_index = Z_SPRITE
	add_child(sprite)
	sprite.play(animation)
	return sprite

# ---------------- choreography helpers ----------------

# Direction 1 is "moving right". The sheets are drawn facing left at
# scale 1, so a right-facing character is mirrored.
func _face(sprite:AnimatedSprite2D, direction:int) -> void:
	sprite.scale.x = 1.0 if direction < 0 else -1.0

func _look_around(seconds:float) -> void:
	looking = true
	look_face = -1
	look_timer = LOOK_FLIP_SECONDS
	await get_tree().create_timer(seconds, false).timeout
	looking = false

# Movement is tweened in whole pixels: a fractional sprite position makes
# the 16px art shimmer over the tile grid.
func _set_sprite_x(value:float, sprite:AnimatedSprite2D) -> void:
	sprite.position.x = roundf(value)

func _set_sprite_y(value:float, sprite:AnimatedSprite2D) -> void:
	sprite.position.y = roundf(value)

func _move_to_x(sprite:AnimatedSprite2D, target_x:float, speed:float) -> void:
	var from:float = sprite.position.x
	var duration:float = maxf(absf(target_x - from) / maxf(speed, 1.0), 0.02)
	var tween:Tween = create_tween()
	tween.tween_method(_set_sprite_x.bind(sprite), from, target_x, duration)
	await tween.finished

# All guards walk at once, one cell apart, and the wait ends when the last
# body has left the room.
func _cross_line(enter_x:float, exit_x:float, speed:float) -> void:
	var direction:int = 1 if exit_x > enter_x else -1
	var last:Tween = null
	for index:int in bots.size():
		var bot:AnimatedSprite2D = bots[index]
		bot.position = Vector2(enter_x - float(direction) * BOT_GAP * float(index), STAND_Y)
		bot.show()
		_face(bot, direction)
		bot.play(&"walk_floor")
		var from:float = bot.position.x
		var duration:float = maxf(absf(exit_x - from) / maxf(speed, 1.0), 0.02)
		var tween:Tween = create_tween()
		tween.tween_method(_set_sprite_x.bind(bot), from, exit_x, duration)
		last = tween
	if last != null:
		await last.finished
	for bot:AnimatedSprite2D in bots:
		bot.hide()

# The hero falls from above the room, lands on the bricks and stands up.
func _drop_in(sprite:AnimatedSprite2D) -> void:
	sprite.position = Vector2(CENTER_X, TOP_START)
	sprite.show()
	sprite.play(&"falling")
	if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.music):
		G.GAME.music.play_sfx("falling_down", 1, true)
	var tween:Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_method(_set_sprite_y.bind(sprite), TOP_START, STAND_Y, FALL_SECONDS)
	await tween.finished
	if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.music):
		G.GAME.music.stop_sfx("falling_down")
		G.GAME.music.play_sfx("step_A")
	sprite.play(&"idle")
	_face(sprite, -1)

func _hide_text() -> void:
	blinking = false
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(subtitle):
		subtitle.hide()

func _show_prompt() -> void:
	if is_instance_valid(prompt):
		prompt.show()
