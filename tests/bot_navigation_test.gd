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
	var concrete:Dictionary = {}
	for x in range(-4, 5):
		concrete[Vector2i(x, 9)] = true
	for y in range(2, 10):
		concrete[Vector2i(-4, y)] = true
		concrete[Vector2i(4, y)] = true
	check(game.find_room_bounds(concrete) == Rect2i(-4, 2, 9, 8), "Room detection must preserve non-zero and negative origins")
	check(game.find_room_bounds({}).size == Vector2i.ZERO, "A missing concrete boundary must not produce a room")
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
	second.position = Vector2(22, 8)
	check(first.blocking_bot(Vector2(1, 0)) == second, "Bots must not enter an occupied body")
	first.position = Vector2(9, 8)
	check(first.blocking_bot(Vector2(-1, 0)) == null, "Overlapping bots must be allowed to separate")
	# Predict the landing through live holes, but target their entrance on
	# the original navigation map. No shortcut is added through brick cells.
	# Grid is initialized below from PATH_GRID for the remaining tests.
	# A bot on a ladder should reserve a side cell and wait for the falling
	# bot to pass, rather than overlap it or reverse in the column.
	game.PATH_GRID[2][2] = G.Tile.LADDER
	for row:PackedInt32Array in game.PATH_GRID:
		game.GRID.append(row.duplicate())
	var falling_hero:Hero_class = Hero_class.new()
	falling_hero.xi = 8
	falling_hero.yi = 2
	falling_hero.position = Vector2(136, 40)
	falling_hero.state = falling_hero.STATE_FALLING
	game.PATH_GRID[3][8] = G.Tile.BRICKS
	game.PATH_GRID[4][8] = G.Tile.BRICKS
	game.GRID[3][8] = G.Tile.TRAP
	game.GRID[4][8] = G.Tile.TRAP
	game.GRID[5][8] = G.Tile.SOLID
	check(paths.predict_fall_landing(game, falling_hero) == Vector2i(8, 4), "Fall prediction should stop on solid support")
	check(paths.player_goal(game, falling_hero) == Vector2i(8, 2), "A dug shaft should target its original-map entrance")
	falling_hero.yi = 4
	falling_hero.position = Vector2(136, 72)
	falling_hero.state = falling_hero.STATE_IDLE
	check(paths.player_goal(game, falling_hero) == Vector2i(8, 2), "A landed hero in a hole should remain a target above the hole")
	falling_hero.xi = 9
	falling_hero.yi = 1
	falling_hero.position = Vector2(152, 24)
	falling_hero.state = falling_hero.STATE_FALLING
	game.GRID[3][9] = G.Tile.TUBE
	check(paths.predict_fall_landing(game, falling_hero) == Vector2i(9, 3), "A falling hero should be predicted to catch a tube")
	falling_hero.ANIM.free()
	falling_hero.free()
	# A falling body protects its free next cell, without stealing a cell
	# already reserved by a walker or stopping an occupant from leaving.
	first.position = Vector2(56, 24)
	first.state = first.STATE_FALLING
	second.position = Vector2(24, 40)
	second.state = second.STATE_IDLE
	game.GRID[2][3] = G.EMPTY_CELL
	var fall_target:Vector2i = Vector2i(3, 2)
	check(game.falling_priority_blocks_step(second, fall_target), "A faller should protect the free cell beneath it")
	game.bot_step_claims[fall_target] = second
	check(not game.falling_priority_blocks_step(second, fall_target), "An existing reservation must not be stolen")
	game.bot_step_claims.erase(fall_target)
	second.position = Vector2(56, 40)
	check(not game.falling_priority_blocks_step(second, fall_target), "An existing occupant must be allowed to finish its step")
	second.position = Vector2(40, 40)
	first.position = Vector2(40, 24)
	first.state = first.STATE_FALLING
	second.position = Vector2(40, 40)
	second.xi = 2
	second.yi = 2
	second.x = 40
	second.y = 40
	second.state = second.STATE_WALK_LADDER
	second.Body = AnimatedSprite2D.new()
	check(second.try_clear_falling_column(first), "Ladder bot should choose a free side cell")
	check(second.priority_target == Vector2i(1, 2), "Side-step should reserve the available adjacent cell")
	second.position = Vector2(24, 40)
	second.xi = 1
	second.x_offset = 0
	check(first.blocking_bot(Vector2(0, 1)) == null, "Falling bot should be able to pass after the side-step")
	check(second.wait_for_priority_faller(), "Side-stepping bot should wait for the faller")
	first.position.y = 57
	check(not second.wait_for_priority_faller(), "Side-stepping bot should resume once the faller passes")
	game.clear_bot_step(second)
	# Traffic further below is not a collision: gravity must keep working
	# until the falling body actually approaches another bot.
	first.position = Vector2(40, 24)
	first.state = first.STATE_FALLING
	second.position = Vector2(40, 56)
	second.state = second.STATE_WALK_FLOOR
	check(first.blocking_bot(Vector2(0, 1)) == null, "A distant bot must not suspend a faller in midair")
	second.position = Vector2(40, 38)
	check(first.blocking_bot(Vector2(0, 1)) == second, "A faller must stop at actual body contact")

	# When a diagonal descent catches a trapped bot's corner, the free
	# horizontal centering component can proceed without body overlap.
	first.state = first.STATE_TRAPPED
	first.position = Vector2(40, 56)
	second.state = second.STATE_FALLING
	second.xi = 3
	second.yi = 2
	second.x = 56
	second.y = 40
	second.x_offset = -4
	second.y_offset = 2
	second.position = Vector2(52, 42)
	second.movement_delay = 0
	second.move_speed = 1
	second.fall_speed = 1
	check(second.blocking_bot(Vector2(1, 1)) == first, "Diagonal corner contact should be detected")
	check(second.try_slide_fall_corner(0.016), "A faller should slide away from a trapped bot's corner")
	check(second.position == Vector2(53, 42) and second.state == second.STATE_FALLING, "Corner slide must preserve height and falling state")

	# Moving up between ladder centers, the bot must reverse smoothly if
	# the new field points down; no teleport or forced completion upward.
	for row_index in range(1, 5):
		game.PATH_GRID[row_index][2] = G.Tile.LADDER
		game.GRID[row_index][2] = G.Tile.LADDER
	game.bot_path_goal = Vector2i(2, 4)
	game.bot_pathfinder.recalculate(game, game.bot_path_goal)
	first.state = first.STATE_IDLE
	first.position = Vector2(160, 160)
	game.clear_bot_step(second)
	second.clear_priority_step()
	second.xi = 2
	second.yi = 2
	second.x = 40
	second.y = 40
	second.x_offset = -3
	second.y_offset = 0
	second.position = Vector2(37, 40)
	second.current_cell = G.Tile.LADDER
	second.ai_direction = Vector2i.RIGHT
	second.ai_target_cell = Vector2i(2, 2)
	check(second.try_round_ladder_corner(), "A bot may start a reserved ladder step near the center")
	check(second.ai_direction == Vector2i.DOWN and second.x_offset == -3, "The turn must preserve its horizontal offset")
	game.clear_bot_step(second)
	second.clear_priority_step()
	second.state = second.STATE_WALK_LADDER
	second.xi = 2
	second.yi = 2
	second.x = 40
	second.y = 40
	second.x_offset = 0
	second.y_offset = -3
	second.position = Vector2(40, 37)
	second.ai_direction = Vector2i.UP
	second.ai_target_cell = Vector2i(2, 1)
	second.ai_route_goal = Vector2i(2, 1)
	second.update_ai_direction()
	check(second.ai_direction == Vector2i.DOWN, "A changed goal should reverse a bot climbing upward")
	check(second.ai_target_cell == Vector2i(2, 2), "Reversal must aim for the current anchor first")
	check(second.position == Vector2(40, 37), "Route changes must not teleport the bot")

	# At a center, discard the old reserved step and immediately select the
	# new direction, even if that old step was blocked by another bot.
	second.y_offset = 0
	second.position = Vector2(40, 40)
	second.ai_direction = Vector2i.UP
	second.ai_target_cell = Vector2i(2, 1)
	second.ai_route_goal = Vector2i(2, 1)
	second.update_ai_direction()
	check(second.ai_direction == Vector2i.DOWN and second.ai_target_cell == Vector2i(2, 3), "A waiting bot must discard its stale target")
	# The bot above a trapped bot must reserve a side step rather than
	# remaining on its head forever and preventing the climb.
	game.clear_bot_step(second)
	first.state = first.STATE_TRAPPED
	first.xi = 2
	first.yi = 3
	first.position = Vector2(40, 56)
	second.clear_priority_step()
	second.state = second.STATE_IDLE
	second.xi = 2
	second.yi = 2
	second.x_offset = 0
	second.y_offset = 0
	second.position = Vector2(40, 40)
	first.request_clear_trap_top()
	check(second.priority_target == Vector2i(3, 2), "A bot on a trapped bot must reserve an available side cell")
	game.clear_bot_step(second)
	second.clear_priority_step()
	# A bot whose support vanished (the trapped bot below climbed away)
	# must fall at once instead of hovering above the hole.
	first.state = first.STATE_IDLE
	first.xi = 3
	first.yi = 2
	first.x = 56
	first.y = 40
	first.x_offset = 0
	first.y_offset = 0
	first.position = Vector2(56, 40)
	first.current_cell = G.EMPTY_CELL
	game.GRID[3][3] = G.Tile.TRAP
	game.clear_bot_step(first)
	first.ensure_supported(0.02)
	check(first.state == first.STATE_FALLING, "An aligned bot above open air must fall at once")
	first.state = first.STATE_WALK_FLOOR
	first.x_offset = 4
	first.position = Vector2(60, 40)
	first.ensure_supported(0.02)
	check(first.state == first.STATE_WALK_FLOOR, "A mid-step walker may finish its step briefly")
	first.ensure_supported(0.4)
	check(first.state == first.STATE_FALLING, "A walker stuck between cells must eventually fall")
	game.GRID[3][3] = G.Tile.SOLID
	first.state = first.STATE_IDLE
	first.x_offset = 0
	first.position = Vector2(56, 40)
	first.ensure_supported(0.4)
	check(first.state == first.STATE_IDLE, "Real floor must keep the bot standing")
	game.GRID[3][3] = G.Tile.TRAP
	first.current_cell = G.Tile.TRAP
	first.ensure_supported(0.5)
	check(first.state == first.STATE_IDLE, "Standing inside a dug row is supported")
	first.current_cell = G.EMPTY_CELL

	# A walker that fell into a dug hole above a ladder must be able to
	# descend it - otherwise the hole becomes an inescapable trap.
	game.clear_bot_step(first)
	first.state = first.STATE_IDLE
	first.xi = 4
	first.yi = 2
	first.x = 72
	first.y = 40
	first.x_offset = 0
	first.y_offset = 0
	first.position = Vector2(72, 40)
	first.current_cell = G.Tile.TRAP
	first.y_dir = 1
	first.movement_delay = 0
	game.GRID[2][4] = G.Tile.TRAP
	game.GRID[3][4] = G.Tile.LADDER
	first.move(0.016)
	check(first.state == first.STATE_WALK_LADDER, "A walker inside a dug hole must grab the ladder under its feet")
	game.GRID[3][4] = G.Tile.BRICKS
	first.state = first.STATE_IDLE
	first.y_dir = 1
	first.movement_delay = 0
	first.move(0.016)
	check(first.state == first.STATE_IDLE and first.y_dir == 0, "Solid ground below must still block the descent")
	first.y_dir = 0

	second.Body.free()
	# Exit is assembled one row at a time, including one visual rung above
	# the room; its logical cells are immediately available for navigation.
	game.clear_bot_step(second)
	game.BOTS_ARR.clear()
	var camera:CAMERA_class = CAMERA_class.new()
	G.CAM = camera
	# Two columns with a deliberate gap in the second hidden ladder.
	for column:int in G.Columns:
		game.GRID[1][column] = G.EMPTY_CELL
	game.exit_hidden_cells.assign([Vector2i(5, 3), Vector2i(5, 2), Vector2i(5, 1), Vector2i(8, 3), Vector2i(8, 1)])
	game.GRID[2][8] = G.EMPTY_CELL
	game.PATH_GRID[0][5] = G.Tile.SOLID
	game.PATH_GRID[0][8] = G.Tile.SOLID
	game.exit_ladder_step_seconds = 0.1
	game.Operate_with_WIN_LADDER()
	check(game.exit_revealing and not game.exit_ready, "Exit must start as a reveal, not appear instantly")
	game.update_exit_ladder(0.1)
	check(game.GRID[3][5] == G.Tile.LADDER and game.GRID[2][5] == G.EMPTY_CELL, "The bottom rung must appear first")
	game.update_exit_ladder(1.0)
	check(game.exit_ready and game.GRID[0][5] == G.Tile.LADDER and game.GRID[0][8] == G.Tile.LADDER, "Each top exit gets a headroom rung")
	check(game.GRID[3][8] == G.Tile.LADDER and game.GRID[1][8] == G.Tile.LADDER and game.GRID[2][8] == G.EMPTY_CELL, "Reveal must not fill gaps between hidden ladders")
	check(game.PATH_GRID[1][5] == G.Tile.LADDER and game.PATH_GRID[1][8] == G.Tile.LADDER, "Bots must see each revealed visible ladder")
	check(game.PATH_GRID[0][5] == G.Tile.SOLID and game.PATH_GRID[0][8] == G.Tile.SOLID, "Bots must not path into the hidden top row")
	check(camera.get_child_count() == 7, "Each marker and headroom rung should get an object")
	camera.W = 320
	camera.H = 176
	camera.configure_room_bounds()
	check(camera.T_bound == -G.Box_W, "Camera must stay below the hidden row")
	var hero:Hero_class = Hero_class.new()
	hero.playable = true
	hero.xi = 5
	hero.yi = 1
	check(not hero.is_solid_cell(5, 0), "The hero must be able to climb into the hidden exit row")
	check(first.is_solid_cell(5, 0), "Bots must remain inside the visible room")
	hero.xi = 8
	check(not hero.is_solid_cell(8, 0), "The hero must be able to use another exit column")
	hero.yi = 0
	check(not hero.is_solid_cell(4, 0), "The hero must be able to step sideways in the hidden row")
	# Digging from a ladder is allowed only at floor level with real
	# ground underneath; otherwise the standing shot rules apply.
	hero.xi = 6
	hero.yi = 3
	hero.y_offset = 0
	game.GRID[4][6] = G.Tile.BRICKS
	check(hero.ladder_shot_supported(), "A ladder user at floor level should dig")
	hero.y_offset = -4
	check(hero.ladder_shot_supported(), "Four pixels above floor level should still dig")
	hero.y_offset = -6
	check(not hero.ladder_shot_supported(), "Higher on the ladder must not dig")
	hero.y_offset = 3
	check(not hero.ladder_shot_supported(), "Below floor level must not dig")
	hero.y_offset = 0
	game.GRID[4][6] = G.Tile.LADDER
	check(not hero.ladder_shot_supported(), "Hanging above a ladder is not standing on the ground")
	game.GRID[4][6] = G.Tile.BRICKS
	# One bonus item appears at the hero spawn point when the exit opens;
	# only the hero collects it, for one extra life (capped at 99).
	game.hero_spawn_index = Vector2i(6, 3)
	game.spawn_bonus_item()
	check(is_instance_valid(game.bonus_item), "The bonus item must spawn at the hero spawn cell")
	check(game.cell_from_position(game.bonus_item.position) == game.hero_spawn_index, "The item must stand exactly at the spawn point")
	game.LIVES = 5
	game.pixel_font = PixelFont.new()
	game.Player_link = hero
	hero.position = game.bonus_item.position
	game.update_bonus_item()
	check(game.bonus_item == null, "The hero must collect the item on contact")
	check(game.LIVES == 6, "The item must award exactly one extra life")
	game.LIVES = 99
	game.spawn_bonus_item()
	hero.position = game.bonus_item.position
	game.update_bonus_item()
	check(game.LIVES == 99, "Extra lives must cap at 99")
	game.Player_link = null
	game.pixel_font.free()

	# Respawn pulsates yo-yo until its cell is free; only then it appears.
	var blocker:Bot_class = Bot_class.new()
	var spawner:Bot_class = Bot_class.new()
	game.BOTS_ARR.append(blocker)
	game.BOTS_ARR.append(spawner)
	var spawn_cell:Vector2i = Vector2i(10, 1)
	spawner.xi = spawn_cell.x
	spawner.yi = spawn_cell.y
	spawner.position = game.get_position_from_GRID_indexes(spawn_cell)
	spawner.state = spawner.STATE_RESPAWN
	blocker.position = spawner.position
	spawner.process_respawn(1.0)
	check(spawner.state == spawner.STATE_RESPAWN, "Respawn must wait while its cell is occupied")
	spawner.process_respawn(1.0)
	check(spawner.state == spawner.STATE_RESPAWN, "The pulse must continue while the cell stays blocked")
	blocker.position = Vector2(0, 0)
	var waited:float = 0.0
	while spawner.state == spawner.STATE_RESPAWN and waited < 2.0:
		spawner.process_respawn(0.1)
		waited += 0.1
	check(spawner.state == spawner.STATE_FALLING, "A free cell at the end of a pulse must complete the respawn")
	spawner.ANIM.free()
	blocker.ANIM.free()
	spawner.free()
	blocker.free()

	hero.ANIM.free()
	hero.free()
	game.finish_level_exit()
	check(game.level_completed, "Exit completion should activate the placeholder once")
	G.CAM = null
	camera.free()
	G.GAME = null
	first.ANIM.free()
	second.ANIM.free()
	first.free()
	second.free()
	game.free()
	if failures == 0:
		print("Bot navigation tests passed")
	quit(1 if failures else 0)
