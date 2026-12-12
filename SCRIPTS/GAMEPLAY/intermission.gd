# Runs on the existing intermission TileMap, without loading another scene.
class_name Intermission_class
extends Node2D

signal finished

# The victory melody is played by the game's music engine, keyed to the
# screen events around this tally; no local soundtrack here.
var hero_sprite:AnimatedSprite2D
var gold_sprite:AnimatedSprite2D
var bot_sprite:AnimatedSprite2D
var rows:Array[PixelFont] = []
var row_icons:Array[CanvasItem] = []
var totals:Array[int] = []
var tally_row:int = 0
var tally_value:int = 0
var tally_timer:float = 0.0
var tally_done:bool = false
var climbed:bool = false
var celebration_time:float = 0.0
var top_y:float
var placeholder_cells:Dictionary = {}

func begin(layer:TileMapLayer, gold_count:int, bot_count:int) -> void:
	# Placeholders in the editor mark positions, not rendered level tiles.
	var hero_cell:Vector2i = Vector2i(6, 11)
	var gold_cell:Vector2i = Vector2i(5, 1)
	var bot_cell:Vector2i = Vector2i(5, 3)
	var total_cell:Vector2i = Vector2i(5, 5)
	for cell:Vector2i in layer.get_used_cells():
		var tile:int = layer.get_cell_atlas_coords(cell).x
		if tile == G.Tile.HERO or tile == G.Tile.GOLD or tile == G.Tile.BOT or tile == G.Tile.WIN_LADDER or tile == G.Tile.SOLID:
			placeholder_cells[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
		match tile:
			G.Tile.HERO:
				hero_cell = cell
				layer.erase_cell(cell)
			G.Tile.GOLD:
				gold_cell = cell
				layer.erase_cell(cell)
			G.Tile.BOT:
				bot_cell = cell
				layer.erase_cell(cell)
			G.Tile.WIN_LADDER:
				total_cell = cell
				layer.erase_cell(cell)
			G.Tile.SOLID:
				layer.erase_cell(cell) # score-layout placeholders
	layer.show()
	hero_sprite = sprite_from_scene(G.Player_SRC, "walk_ladder")
	hero_sprite.position = cell_center(hero_cell + Vector2i.LEFT)
	var ladder_top:int = hero_cell.y
	for cell:Vector2i in layer.get_used_cells():
		if cell.x == hero_cell.x - 1 and layer.get_cell_atlas_coords(cell).x == G.Tile.LADDER:
			ladder_top = mini(ladder_top, cell.y)
	top_y = cell_center(Vector2i(hero_cell.x - 1, ladder_top - 1)).y
	hero_sprite.play("walk_ladder", 0.55)
	gold_sprite = sprite_from_scene(G.Object_SRC, "gold")
	gold_sprite.position = cell_center(gold_cell)
	gold_sprite.hide()
	if is_instance_valid(G.GAME.sparkles):
		G.GAME.sparkles.register_source(gold_sprite)
	bot_sprite = sprite_from_scene(G.BOT_SRC, "idle")
	bot_sprite.position = cell_center(bot_cell)
	bot_sprite.scale.x = 1 # face left
	bot_sprite.stop()
	bot_sprite.hide()
	var total_label:PixelFont = make_text(total_cell, "TOTAL")
	total_label.hide()
	row_icons = [gold_sprite, bot_sprite, total_label]
	for cell:Vector2i in [gold_cell, bot_cell, total_cell]:
		var label:PixelFont = make_text(Vector2i(10, cell.y), "    0  POINTS")
		label.hide()
		rows.append(label)
	totals = [gold_count * 100, bot_count * 100, (gold_count + bot_count) * 100]
	show_row(0)

func restore_placeholders(layer:TileMapLayer) -> void:
	for cell:Vector2i in placeholder_cells:
		var data:Array = placeholder_cells[cell]
		layer.set_cell(cell, data[0], data[1], data[2])

func sprite_from_scene(scene:PackedScene, animation:StringName) -> AnimatedSprite2D:
	var template:Node = scene.instantiate()
	var body:AnimatedSprite2D = template.get_node("Body") as AnimatedSprite2D
	var frames:SpriteFrames = body.sprite_frames
	# The same outline shader as the in-game characters (the black
	# contour material lives on the template Body) - captured before
	# the template node is freed.
	var body_material:Material = body.material
	if template is Character_class:
		(template as Character_class).ANIM.free()
	template.free()
	var sprite:AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.material = body_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_as_relative = false
	sprite.z_index = 1000
	add_child(sprite)
	sprite.play(animation)
	return sprite

func make_text(cell:Vector2i, text:String) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.char_size = Vector2(10, 10)
	label.spacing = -1
	label.horizontal_alignment = -1
	label.vertical_alignment = 0
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.z_as_relative = false
	label.z_index = 1000
	label.position = Vector2(cell * G.Box_W)
	label.size = Vector2(150, G.Box_W)
	add_child(label)
	label.set_text(text)
	return label

func cell_center(cell:Vector2i) -> Vector2:
	return Vector2(cell * G.Box_W) + Vector2(G.Box_hW, G.Box_hW)

func show_row(index:int) -> void:
	row_icons[index].show()
	rows[index].show()
	rows[index].set_text("    0  POINTS")
	tally_value = 0
	tally_timer = 0.0

func _process(delta:float) -> void:
	if not climbed:
		hero_sprite.position.y = move_toward(hero_sprite.position.y, top_y, 12.0 * delta)
		if hero_sprite.position.y <= top_y:
			climbed = true
			hero_sprite.play("winner")
			# The shake-off: gold dust flies off the hero like anvil
			# sparks (up-left, gravity, fading) for the whole tally.
			if is_instance_valid(G.GAME) and is_instance_valid(G.GAME.sparkles):
				G.GAME.sparkles.set_shake_emitter(hero_sprite)
	if not tally_done:
		tally_timer += delta
		if tally_timer >= 0.16:
			tally_timer = 0.0
			if tally_value < totals[tally_row]:
				tally_value = mini(tally_value + 100, totals[tally_row])
				rows[tally_row].set_text(str(tally_value).lpad(5, " ") + "  POINTS")
			else:
				tally_row += 1
				if tally_row >= rows.size():
					tally_done = true
				else:
					show_row(tally_row)
	if climbed and tally_done:
		celebration_time += delta
		if celebration_time >= 5.0:
			set_process(false)
			finished.emit()
