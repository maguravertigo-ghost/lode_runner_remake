# Reverse wave field. Edges model the grid movement rules, so bots can follow
# a decreasing distance toward the player without a global A* per bot.
extends RefCounted

const DIRECTIONS:Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var distances:Array[PackedInt32Array] = []

func in_bounds(cell:Vector2i) -> bool:
	return cell.x >= 0 and cell.x < G.Columns and cell.y >= 0 and cell.y < G.Rows

# A dug hole is an open cell even though the static map keeps the brick:
# the championship bots chase through open holes and fall into them.
func tile_at(game, cell:Vector2i) -> int:
	if game.PATH_GRID[cell.y][cell.x] == G.Tile.BRICKS and game.GRID[cell.y][cell.x] == G.Tile.TRAP:
		return G.Tile.TRAP
	return game.PATH_GRID[cell.y][cell.x]

func walkable(game, cell:Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	var tile:int = tile_at(game, cell)
	return tile != G.Tile.BRICKS and tile != G.Tile.SOLID

func can_step(game, start:Vector2i, finish:Vector2i) -> bool:
	if not walkable(game, start) or not walkable(game, finish):
		return false
	var direction:Vector2i = finish - start
	var tile:int = tile_at(game, start)
	var below:Vector2i = start + Vector2i.DOWN
	# Floor support is checked on the STATIC map on purpose: the chase
	# routes over a freshly dug floor and the bot physically falls into
	# the pit - that is the trap game. Only the cells themselves (holes
	# in walls) use the live map.
	var below_tile:int = G.Tile.SOLID
	if in_bounds(below):
		below_tile = game.PATH_GRID[below.y][below.x]
	if direction == Vector2i.UP:
		return tile == G.Tile.LADDER
	if direction == Vector2i.DOWN:
		return tile == G.Tile.LADDER or tile == G.Tile.TUBE or tile == G.Tile.TRAP or below_tile <= G.Tile.LADDER
	# A false brick (PIT) hides an empty cell: cross it from any side like
	# air. A dug hole with floor under it is a passage, not a pit.
	if direction == Vector2i.LEFT or direction == Vector2i.RIGHT:
		return tile == G.Tile.LADDER or tile == G.Tile.TUBE or below_tile >= G.Tile.LADDER
	return false

# If the player is in a newly dug brick cell, aim at the nearest original
# walkable cell, preferring the space above the hole.
func project_goal(game, goal:Vector2i) -> Vector2i:
	if not in_bounds(goal):
		return Vector2i(-1, -1)
	if walkable(game, goal):
		return goal
	var queue:Array[Vector2i] = [goal]
	var visited:Dictionary = {goal: true}
	var head:int = 0
	var directions:Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
	while head < queue.size():
		var cell:Vector2i = queue[head]
		head += 1
		for direction:Vector2i in directions:
			var candidate:Vector2i = cell + direction
			if not in_bounds(candidate) or visited.has(candidate):
				continue
			if walkable(game, candidate):
				return candidate
			visited[candidate] = true
			queue.append(candidate)
	return Vector2i(-1, -1)

# Predict only the current vertical fall using the live grid. This is not a
# player route: input, new holes and moving bots may change the landing later.
func predict_fall_landing(game, hero:Hero_class) -> Vector2i:
	var cell:Vector2i = Vector2i(hero.xi, hero.yi)
	if not in_bounds(cell):
		return game.cell_from_position(hero.position)
	while cell.y + 1 < G.Rows:
		var below:Vector2i = cell + Vector2i.DOWN
		var below_tile:int = game.GRID[below.y][below.x]
		if below_tile == G.Tile.BRICKS or below_tile == G.Tile.SOLID or game.trapped_bot_at(below) or game.bot_head_at(below) != null:
			return cell
		cell = below
		# The movement code catches tubes on entry and lands above ladder or
		# solid support after entering a new cell.
		if game.GRID[cell.y][cell.x] == G.Tile.TUBE:
			return cell
		if cell.y + 1 >= G.Rows:
			return cell
		below = cell + Vector2i.DOWN
		below_tile = game.GRID[below.y][below.x]
		if below_tile > G.Tile.TUBE or game.trapped_bot_at(below) or game.bot_head_at(below) != null:
			return cell
	return cell

# The goal is the player's own cell - open dug holes included, so a bot
# follows him through a fresh hole instead of freezing outside the brick.
func player_goal(game, hero:Hero_class) -> Vector2i:
	var cell:Vector2i = game.cell_from_position(hero.position)
	if hero.state == Character_class.STATE_FALLING:
		cell = predict_fall_landing(game, hero)
	if walkable(game, cell):
		return cell
	return project_goal(game, cell)

func distance_at(cell:Vector2i) -> int:
	if not in_bounds(cell) or distances.is_empty():
		return -1
	return distances[cell.y][cell.x]

# One O(4) choice from the current field, independent of debug route updates.
func next_step(game, start:Vector2i) -> Vector2i:
	if not in_bounds(start) or distances.is_empty() or distances[start.y][start.x] <= 0:
		return start
	for direction:Vector2i in DIRECTIONS:
		var candidate:Vector2i = start + direction
		if in_bounds(candidate) and distances[candidate.y][candidate.x] == distances[start.y][start.x] - 1 and can_step(game, start, candidate):
			return candidate
	return start

# Find a real alternate route around occupied cells. Do not start by backing
# away from the planned direction; if there is no route the bot just waits.
func find_detour(game, start:Vector2i, goal:Vector2i, blocked:Dictionary, forward:Vector2i) -> Array[Vector2i]:
	var result:Array[Vector2i] = []
	if not in_bounds(start) or not in_bounds(goal) or start == goal:
		return result
	var queue:Array[Vector2i] = [start]
	var previous:Dictionary = {start: start}
	var head:int = 0
	while head < queue.size() and not previous.has(goal):
		var current:Vector2i = queue[head]
		head += 1
		for direction:Vector2i in DIRECTIONS:
			if current == start and direction == -forward:
				continue
			var candidate:Vector2i = current + direction
			if not in_bounds(candidate) or previous.has(candidate):
				continue
			if blocked.has(candidate) and candidate != goal:
				continue
			if not can_step(game, current, candidate):
				continue
			previous[candidate] = current
			queue.append(candidate)
	if not previous.has(goal):
		return result
	var cell:Vector2i = goal
	while cell != start:
		result.push_front(cell)
		cell = previous[cell]
	return result

func recalculate(game, goal:Vector2i) -> void:
	distances.clear()
	for row in G.Rows:
		var line:PackedInt32Array = PackedInt32Array()
		line.resize(G.Columns)
		line.fill(-1)
		distances.append(line)
	if not walkable(game, goal):
		return
	var queue:Array[Vector2i] = [goal]
	distances[goal.y][goal.x] = 0
	var head:int = 0
	while head < queue.size():
		var current:Vector2i = queue[head]
		head += 1
		for direction:Vector2i in DIRECTIONS:
			var previous:Vector2i = current + direction
			if in_bounds(previous) and distances[previous.y][previous.x] == -1 and can_step(game, previous, current):
				distances[previous.y][previous.x] = distances[current.y][current.x] + 1
				queue.append(previous)

func make_path(game, start:Vector2i) -> Array[Vector2i]:
	var path:Array[Vector2i] = []
	if not in_bounds(start) or distances.is_empty() or distances[start.y][start.x] < 0:
		return path
	var cell:Vector2i = start
	path.append(cell)
	while distances[cell.y][cell.x] > 0:
		var next:Vector2i = cell
		for direction:Vector2i in DIRECTIONS:
			var candidate:Vector2i = cell + direction
			if in_bounds(candidate) and distances[candidate.y][candidate.x] == distances[cell.y][cell.x] - 1 and can_step(game, cell, candidate):
				next = candidate
				break
		if next == cell:
			break
		path.append(next)
		cell = next
	return path
