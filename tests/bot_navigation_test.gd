# Run with: godot --headless --path . --script res://tests/bot_navigation_test.gd
extends SceneTree

const BotPaths = preload("res://SCRIPTS/GAMEPLAY/bot_paths.gd")
var failures:int = 0

func check(condition:bool, message:String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var game:Game_class = Game_class.new()
	for y in G.Rows:
		var row:PackedInt32Array = PackedInt32Array()
		row.resize(G.Columns)
		row.fill(G.EMPTY_CELL)
		game.PATH_GRID.append(row)
	for x in G.Columns:
		game.PATH_GRID[4][x] = G.Tile.BRICKS
	game.PATH_GRID[3][2] = G.Tile.PIT
	game.PATH_GRID[4][2] = G.EMPTY_CELL
	var paths = BotPaths.new()
	check(paths.can_step(game, Vector2i(2, 2), Vector2i(2, 3)), "PIT must allow entry from above")
	check(paths.can_step(game, Vector2i(2, 3), Vector2i(2, 4)), "PIT must allow exit below")
	check(not paths.can_step(game, Vector2i(1, 3), Vector2i(2, 3)), "PIT must block side entry")
	check(not paths.can_step(game, Vector2i(2, 3), Vector2i(3, 3)), "PIT must block side exit")
	game.PATH_GRID[4][2] = G.Tile.LADDER
	check(not paths.can_step(game, Vector2i(2, 4), Vector2i(2, 3)), "PIT must block entry from below")

	var first:Bot_class = Bot_class.new()
	var second:Bot_class = Bot_class.new()
	first.position = Vector2(8, 8)
	second.position = Vector2(40, 8)
	game.BOTS_ARR.append(first)
	game.BOTS_ARR.append(second)
	var target:Vector2i = Vector2i(1, 0)
	check(game.request_bot_step(first, target), "First request should claim a free cell")
	check(not game.request_bot_step(second, target), "Second bot must wait for the claim")
	game.clear_bot_step(first)
	check(game.request_bot_step(second, target), "Next queued bot should receive the released cell")
	game.clear_bot_step(second)
	G.GAME = game
	second.position = Vector2(24, 8)
	check(first.blocking_bot(Vector2(1, 0)) == second, "Bots must not enter an occupied body")
	first.position = Vector2(9, 8)
	check(first.blocking_bot(Vector2(-1, 0)) == null, "Overlapping bots must be allowed to separate")
	G.GAME = null
	first.ANIM.free()
	second.ANIM.free()
	first.free()
	second.free()
	game.free()
	if failures == 0:
		print("Bot navigation tests passed")
	quit(1 if failures else 0)
