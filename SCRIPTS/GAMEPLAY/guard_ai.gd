# Faithful port of the original engine's guard heuristic, decoded from the
# Apple II disassembly (XekriRedmane/lode_runner_reveng main.asm):
# DETERMINE_GUARD_MOVE / DETERMINE_GUARD_LEFT_RIGHT_LIMITS /
# SHOULD_GUARD_MOVE_{LEFT,RIGHT,UP_OR_DOWN} / GUARD_FIND_CANDIDATE_ROW_* /
# PSEUDO_DISTANCE. No RNG and no navigation points: every cell step re-scores
# local candidates. See docs/GUARD_AI.md and tools/guard_ai_sim.py.
class_name GuardAI
extends RefCounted

# ---------------------------------------------------------------------------
# Cell model. PATH_GRID is the static map (the asm's background page 2): a dug
# hole keeps its brick there while GRID shows G.Tile.TRAP on the live page.
# The room grid is 16 rows (row 0 hidden headroom, row 15 the stone floor) and
# the concrete U walls sit at x=0 and x=G.Columns-1.
# ---------------------------------------------------------------------------

static func bg_tile(game, x:int, y:int) -> int:
	if x < 0 or x >= G.Columns or y < 0 or y >= G.Rows:
		return G.Tile.SOLID
	return game.PATH_GRID[y][x]

static func player_cell(game) -> Vector2i:
	var hero = game.Player_link
	if hero == null or not is_instance_valid(hero):
		return Vector2i(-1, -1)
	return Vector2i(hero.xi, hero.yi)

# PSEUDO_DISTANCE (asm ORG $72D4). The landing row picks the bucket: the
# player's row beats "above", "above" beats "below". On the player's row the
# score is |player_col - guard_col| - independent of the candidate column.
static func pseudo_distance(guard:Vector2i, col:int, row:int, player:Vector2i) -> int:
	if row == player.y:
		return absi(player.x - guard.x)
	if row > player.y:
		return 200 + (row - player.y)
	return 100 + (player.y - row)

# Same-row direct chase: walk straight to the player while every cell between
# is ladder/tube, bottom row, or has real support below. Dug holes below pass
# (the guard walks over and falls in); an open pit or false brick below aborts
# the chase and falls through to the candidate scoring. No detection radius.
static func same_row_step(game, guard:Vector2i, player:Vector2i) -> int:
	if guard.y != player.y or player.x == guard.x:
		return 0
	var step:int = 1 if player.x > guard.x else -1
	var x:int = guard.x
	while x != player.x:
		x += step
		var cell:int = bg_tile(game, x, guard.y)
		if cell == G.Tile.LADDER or cell == G.Tile.TUBE or guard.y >= G.Rows - 1:
			continue
		var below:int = bg_tile(game, x, guard.y + 1)
		if below == G.EMPTY_CELL or below == G.Tile.PIT:
			return 0
	return step

# GUARD_FIND_CANDIDATE_ROW_BELOW (asm ORG $739A): fall through empty cells and
# false bricks until a brick/stone floor. Passing a non-empty rung checks side
# ledges (tube at the side, or solid below-side) as a catch row; when the catch
# row is already at/below the player, stop there.
static func find_row_below(game, col:int, row:int, player_row:int) -> int:
	var tmp:int = row + 1
	var curr:int = -1
	while tmp <= G.Rows - 1:
		var below:int = bg_tile(game, col, tmp + 1)
		if below == G.Tile.BRICKS or below == G.Tile.SOLID:
			return tmp
		if bg_tile(game, col, tmp) != G.EMPTY_CELL:
			for dx:int in [-1, 1]:
				var nx:int = col + dx
				if nx < 1 or nx > G.Columns - 2:
					continue
				var ok:bool = bg_tile(game, nx, tmp) == G.Tile.TUBE
				var side_below:int = bg_tile(game, nx, tmp + 1)
				if side_below == G.Tile.BRICKS or side_below == G.Tile.SOLID or side_below == G.Tile.LADDER:
					ok = true
				if ok:
					curr = tmp
					if curr >= player_row:
						return curr
					break
		tmp += 1
	if curr >= 0:
		return curr
	return G.Rows - 1

# GUARD_FIND_CANDIDATE_ROW_ABOVE (asm ORG $72FD): climb while the cell is a
# ladder. At each rung, corner cells (blocked at the side, or tube one row
# above-side) end the climb early when the new row is at/above the player.
static func find_row_above(game, col:int, row:int, player_row:int) -> int:
	var tmp:int = row
	while tmp > 1 and bg_tile(game, col, tmp) == G.Tile.LADDER:
		var blocked:bool = false
		if col - 1 >= 1:
			blocked = bg_tile(game, col - 1, tmp) == G.Tile.BRICKS \
				or bg_tile(game, col - 1, tmp) == G.Tile.SOLID \
				or bg_tile(game, col - 1, tmp) == G.Tile.LADDER
			if not blocked:
				blocked = bg_tile(game, col - 1, tmp - 1) == G.Tile.TUBE
		if blocked and tmp - 1 <= player_row:
			return tmp - 1
		blocked = false
		if col + 1 <= G.Columns - 2:
			blocked = bg_tile(game, col + 1, tmp) == G.Tile.BRICKS \
				or bg_tile(game, col + 1, tmp) == G.Tile.SOLID \
				or bg_tile(game, col + 1, tmp) == G.Tile.LADDER
			if not blocked:
				blocked = bg_tile(game, col + 1, tmp - 1) == G.Tile.TUBE
		if blocked and tmp - 1 <= player_row:
			return tmp - 1
		tmp -= 1
	return maxi(tmp, 1)

# Reach limits (asm ORG $743E): walk outward while the row is standable -
# ladder/tube cells extend, so does the bottom row, otherwise the cell below
# must be brick/stone/ladder. The first cell over a gap is included: it is the
# fall point. Walls stop the reach and exclude their column.
static func reach_left(game, guard:Vector2i) -> int:
	var l:int = guard.x
	while l > 0:
		var cell:int = bg_tile(game, l - 1, guard.y)
		if cell == G.Tile.BRICKS or cell == G.Tile.SOLID:
			break
		if cell == G.Tile.LADDER or cell == G.Tile.TUBE:
			l -= 1
			continue
		if guard.y >= G.Rows - 1:
			l -= 1
			continue
		var below:int = bg_tile(game, l - 1, guard.y + 1)
		if below == G.Tile.BRICKS or below == G.Tile.SOLID or below == G.Tile.LADDER:
			l -= 1
			continue
		l -= 1
		break
	return l

static func reach_right(game, guard:Vector2i) -> int:
	var r:int = guard.x
	while r < G.Columns - 1:
		var cell:int = bg_tile(game, r + 1, guard.y)
		if cell == G.Tile.BRICKS or cell == G.Tile.SOLID:
			break
		if cell == G.Tile.LADDER or cell == G.Tile.TUBE:
			r += 1
			continue
		if guard.y >= G.Rows - 1:
			r += 1
			continue
		var below:int = bg_tile(game, r + 1, guard.y + 1)
		if below == G.Tile.BRICKS or below == G.Tile.SOLID or below == G.Tile.LADDER:
			r += 1
			continue
		r += 1
		break
	return r

# All candidate actions ranked exactly as the original would pick them:
# the same-row chase first, then scored candidates sorted by (score,
# evaluation order). Extra entries are fallbacks used only when the better
# action is blocked by another bot (the reservation system can deadlock,
# while the original simply waited forever).
static func rank_actions(game, bot) -> Array[Vector2i]:
	var ranked:Array[Vector2i] = []
	var guard:Vector2i = Vector2i(bot.xi, bot.yi)
	var player:Vector2i = player_cell(game)
	if player.x < 0:
		return ranked
	var direct:int = same_row_step(game, guard, player)
	if direct != 0:
		ranked.append(Vector2i(direct, 0))
	var scored:Array[Vector3i] = []
	var seq:int = 0
	if guard.y < G.Rows - 1:
		var below:int = bg_tile(game, guard.x, guard.y + 1)
		if below != G.Tile.BRICKS and below != G.Tile.SOLID:
			var down_row:int = find_row_below(game, guard.x, guard.y, player.y)
			scored.append(Vector3i(pseudo_distance(guard, guard.x, down_row, player), seq, 2))
			seq += 1
	if guard.y > 0 and bg_tile(game, guard.x, guard.y) == G.Tile.LADDER:
		var up_row:int = find_row_above(game, guard.x, guard.y, player.y)
		scored.append(Vector3i(pseudo_distance(guard, guard.x, up_row, player), seq, 1))
		seq += 1
	var x:int = reach_left(game, guard)
	while x < guard.x:
		if guard.y < G.Rows - 1:
			var below:int = bg_tile(game, x, guard.y + 1)
			if below != G.Tile.BRICKS and below != G.Tile.SOLID:
				var fall_row:int = find_row_below(game, x, guard.y, player.y)
				scored.append(Vector3i(pseudo_distance(guard, x, fall_row, player), seq, 4))
				seq += 1
		if guard.y > 0 and bg_tile(game, x, guard.y) == G.Tile.LADDER:
			var climb_row:int = find_row_above(game, x, guard.y, player.y)
			scored.append(Vector3i(pseudo_distance(guard, x, climb_row, player), seq, 4))
			seq += 1
		x += 1
	x = reach_right(game, guard)
	while x > guard.x:
		if guard.y < G.Rows - 1:
			var below:int = bg_tile(game, x, guard.y + 1)
			if below != G.Tile.BRICKS and below != G.Tile.SOLID:
				var fall_row:int = find_row_below(game, x, guard.y, player.y)
				scored.append(Vector3i(pseudo_distance(guard, x, fall_row, player), seq, 3))
				seq += 1
		if guard.y > 0 and bg_tile(game, x, guard.y) == G.Tile.LADDER:
			var climb_row:int = find_row_above(game, x, guard.y, player.y)
			scored.append(Vector3i(pseudo_distance(guard, x, climb_row, player), seq, 3))
			seq += 1
		x -= 1
	scored.sort_custom(func(a:Vector3i, b:Vector3i) -> bool:
		if a.x != b.x:
			return a.x < b.x
		return a.y < b.y)
	for entry:Vector3i in scored:
		# entry.z: 1=up, 2=down, 3=right, 4=left (evaluation slots)
		var direction:Vector2i = [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT][int(entry.z)]
		if not ranked.has(direction):
			ranked.append(direction)
	return ranked

# DETERMINE_GUARD_MOVE: the direction of one cell step, or ZERO to stand
# still (no candidate scores below 255 - the authentic trap behaviour).
static func decide(game, bot) -> Vector2i:
	var ranked:Array[Vector2i] = rank_actions(game, bot)
	if ranked.is_empty():
		return Vector2i.ZERO
	return ranked[0]
