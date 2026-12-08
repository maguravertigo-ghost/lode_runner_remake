extends Node2D

const PATH_COLORS:Array[Color] = [Color.CYAN, Color.ORANGE, Color.MAGENTA]

func _process(_delta:float) -> void:
	if G.CAM != null and G.CAM.Debug_draw_grid:
		queue_redraw()
	elif visible:
		queue_redraw()

func _draw() -> void:
	if G.CAM == null or not G.CAM.Debug_draw_grid or G.GAME == null or not G.GAME.gameplay_active:
		return
	for index in G.GAME.BOTS_ARR.size():
		var bot:Bot_class = G.GAME.BOTS_ARR[index]
		if not is_instance_valid(bot) or not G.GAME.bot_debug_paths.has(bot):
			continue
		var path:Array = G.GAME.bot_debug_paths[bot]
		var color:Color = PATH_COLORS[index % PATH_COLORS.size()]
		for point in path.size():
			var center:Vector2 = G.GAME.get_position_from_GRID_indexes(path[point])
			draw_circle(center, 1.5, color)
			if point > 0:
				var previous:Vector2 = G.GAME.get_position_from_GRID_indexes(path[point - 1])
				draw_line(previous, center, color, 1.0)
		if not path.is_empty():
			draw_line(bot.position, G.GAME.get_position_from_GRID_indexes(path[0]), color, 1.0)
