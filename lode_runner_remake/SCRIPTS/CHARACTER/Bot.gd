## Base class for all of Characters
class_name Bot_class
extends Character_class

# params~
var gold_pocket:int = 0

var is_empty_cell:bool = false

# AI / pathfinding (wave / BFS from player)
static var DIST_MAP: Array = []
static var DIST_MAP_HERO_CELL: Vector2i = Vector2i(-999, -999)
static var DIST_DIRTY: bool = true
static var DIST_READY: bool = false

var stuck_timer: int = 0
var last_pos: Vector2i = Vector2i(-999, -999)

# methods~
func _ready() -> void:
	#state = undefined
	move_speed = 1
	fall_speed = 1
	
	ANIM.Body_link = Body
	
	ANIM.ADD_Anim_Layer(_idle, 0, 1, 2.0)	  # 8 кадров/сек
	ANIM.ADD_Anim_Layer(_walk_floor, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_walk_ladder, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_walk_tube, 0, 3, 12.0)
	ANIM.ADD_Anim_Layer(_falling, 0, 3, 10.0)
	ANIM.ADD_Anim_Layer(_trapped, 0, 0, 1.0, true)
	ANIM.ADD_Anim_Layer(_respawn, 0, 3, 10.0, true)
	ANIM.ADD_Anim_Layer(_die, 0, 3, 10.0, true)
	
	ANIM.switch(_idle)

func _process(delta: float) -> void:
	# Считываем направления из глобальных флагов (установленных Controls_HUD)
	if state == STATE_DIE:
		#prints("state == STATE_DIE ~ ", ANIM.anim_speed)
		ANIM.process(delta)
		if ANIM.anim_speed == 0:
			# respawn at random position~
			if is_empty_cell == false:
				var random_xi:int = randi_range(G.Columns - 5, G.Columns - 2)
				var respawn_inex_vec:Vector2i
				respawn_inex_vec = Vector2i(random_xi, 0)
				var get_cell_val:int = G.GAME.GRID[0][random_xi]
				if get_cell_val == G.EMPTY_CELL:
					is_empty_cell = true
					G.GAME.GRID[yi][xi] = G.Tile.BRICKS
					Bot_class.mark_dirty()
					var new_position_vec:Vector2i = G.GAME.get_position_from_GRID_indexes(respawn_inex_vec)
					setup(new_position_vec.x, new_position_vec.y, respawn_inex_vec.x, respawn_inex_vec.y)
					enter_state(STATE_RESPAWN)
		return
	else:
		if state == STATE_TRAPPED:
			#if ANIM.anim_speed == 0:
				#enter_state(STATE_DIE)
				#is_empty_cell = false
			return
		else:
			if state == STATE_RESPAWN:
				ANIM.process(delta)
				if ANIM.anim_speed == 0:
					enter_state(STATE_FALLING)
				return

	# AI: wave pathfinding towards player
	if G.Player == null:
		x_dir = 0
		y_dir = 0
		move(delta)
		return

	ensure_dist_map()

	var cur_cell: Vector2i = Vector2i(xi, yi)
	var cur_dist: int = _dist_at(cur_cell)


	# choose movement neighbour with smaller distance
	var best_nb: Vector2i = Vector2i(-1, -1)
	var best_d: int = cur_dist
	var has_best: bool = false
	for nb in _neighbors(cur_cell):
		var npos: Vector2i = nb["pos"]
		var nd: int = _dist_at(npos)
		if nd >= 0 and (cur_dist < 0 or nd < cur_dist) and nd < best_d:
			best_d = nd
			best_nb = npos
			has_best = true
	# if cur_dist < 0 (unreachable) try any reachable neighbour
	if not has_best and cur_dist < 0:
		for nb in _neighbors(cur_cell):
			var npos: Vector2i = nb["pos"]
			var nd: int = _dist_at(npos)
			if nd >= 0 and (not has_best or nd < best_d):
				best_d = nd
				best_nb = npos
				has_best = true

	if has_best:
		if best_nb.x > xi:
			x_dir = 1
		elif best_nb.x < xi:
			x_dir = -1
		else:
			x_dir = 0
		if best_nb.y > yi:
			y_dir = 1
		elif best_nb.y < yi:
			y_dir = -1
		else:
			y_dir = 0
	else:
		x_dir = 0
		y_dir = 0

	# stuck detection: do not recompute map on stuck; just wait for path to clear
	if Vector2i(xi, yi) == last_pos:
		stuck_timer += 1
		if stuck_timer > 90:
			stuck_timer = 0
	else:
		stuck_timer = 0
		last_pos = Vector2i(xi, yi)

	if x_dir != 0:
		face_dir = -x_dir
		Body.scale.x = face_dir

	# Вызываем базовый метод движения
	move(delta)

# ------------------------------------------------
# Wave / BFS distance map (from player)
# ------------------------------------------------
static func ensure_dist_map() -> void:
	if G.GAME == null or G.Player == null:
		return
	var hero_cell: Vector2i = Vector2i(G.Player.xi, G.Player.yi)
	if DIST_READY and not DIST_DIRTY and hero_cell == DIST_MAP_HERO_CELL:
		return

	recompute_dist_map()

static func mark_dirty() -> void:

	DIST_DIRTY = true

static func recompute_dist_map() -> void:
	if G.GAME == null or G.Player == null:
		return
	var hero_cell: Vector2i = Vector2i(G.Player.xi, G.Player.yi)
	DIST_MAP_HERO_CELL = hero_cell
	DIST_DIRTY = false

	# init dist map
	if DIST_MAP.size() != G.Rows:
		DIST_MAP.clear()
		DIST_MAP.resize(G.Rows)
		for y in G.Rows:
			var row: PackedInt32Array = PackedInt32Array()
			row.resize(G.Columns)
			row.fill(-1)
			DIST_MAP[y] = row
	for y in G.Rows:
		for x in G.Columns:
			DIST_MAP[y][x] = -1

	var N: int = G.Columns * G.Rows
	# forward neighbors per cell (flat indices)
	var fwd: Array = []
	fwd.resize(N)
	for i in N:
		var x: int = i % G.Columns
		var y: int = i / G.Columns
		var nbs: Array[int] = []
		var cell_nbs: Array = _neighbors(Vector2i(x, y))
		for nb in cell_nbs:
			var p: Vector2i = nb["pos"]
			nbs.append(p.y * G.Columns + p.x)
		fwd[i] = nbs
	# reverse adjacency
	var rev: Array = []
	rev.resize(N)
	for i in N:
		rev[i] = []
	for i in N:
		for j in fwd[i]:
			rev[j].append(i)

	var hero_idx: int = hero_cell.y * G.Columns + hero_cell.x
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(N)
	dist.fill(-1)
	dist[hero_idx] = 0
	var queue: Array[int] = [hero_idx]
	while queue.size() > 0:
		var cur: int = queue.pop_front()
		for pred in rev[cur]:
			if dist[pred] != -1:
				continue
			var px: int = pred % G.Columns
			var py: int = pred / G.Columns
			if _is_solid(px, py):
				continue
			dist[pred] = dist[cur] + 1
			queue.append(pred)

	for i in N:
		var x: int = i % G.Columns
		var y: int = i / G.Columns
		DIST_MAP[y][x] = dist[i]
	var reachable:int = 0
	for i in N:
		if dist[i] >= 0:
			reachable += 1
	DIST_READY = true


static func _dist_at(pos: Vector2i) -> int:
	if pos.x < 0 or pos.x >= G.Columns or pos.y < 0 or pos.y >= G.Rows:
		return -1
	if DIST_MAP.size() != G.Rows:
		return -1
	return int(DIST_MAP[pos.y][pos.x])

# ------------------------------------------------
# movement helpers (static)
# ------------------------------------------------
static func _neighbors(pos: Vector2i) -> Array:
	var result: Array = []
	var x: int = pos.x
	var y: int = pos.y

	# horizontal moves
	for dx in [-1, 1]:
		var nx: int = x + dx
		var ny: int = y
		if not _in_bounds(nx, ny):
			continue
		if _is_solid(nx, ny):
			continue
		var target_val: int = _cell(nx, ny)
		if target_val == G.Tile.TRAP:
			continue # avoid holes
		var below: int = _cell(nx, ny + 1) if (ny + 1 < G.Rows) else G.Tile.SOLID
		if below >= G.Tile.TUBE:
			result.append({"pos": Vector2i(nx, ny), "cost": 1})
		else:
			var land_y: int = _fall_landing(nx, ny)
			if land_y >= 0 and land_y != y:
				result.append({"pos": Vector2i(nx, land_y), "cost": max(1, land_y - y + 1)})

	# vertical ladder moves
	for dy in [-1, 1]:
		var nx: int = x
		var ny: int = y + dy
		if not _in_bounds(nx, ny):
			continue
		if _is_solid(nx, ny):
			continue
		var cur_val: int = _cell(x, y)
		var target_val: int = _cell(nx, ny)
		var ladderish: bool = (cur_val == G.Tile.LADDER or cur_val == G.Tile.WIN_LADDER or target_val == G.Tile.LADDER or target_val == G.Tile.WIN_LADDER)
		if ladderish and target_val != G.Tile.TRAP:
			result.append({"pos": Vector2i(nx, ny), "cost": 1})

	# drop from tube
	var cur_val: int = _cell(x, y)
	if cur_val == G.Tile.TUBE:
		var ly: int = _fall_landing(x, y + 1)
		if ly >= 0 and ly != y:
			var c2: int = _cell(x, ly)
			if c2 != G.Tile.TRAP:
				result.append({"pos": Vector2i(x, ly), "cost": max(1, ly - y)})

	return result

static func _fall_landing(x: int, start_y: int) -> int:
	var y: int = start_y
	while y < G.Rows:
		var c: int = _cell(x, y)
		if c == G.Tile.TUBE or c == G.Tile.TRAP:
			return y
		var below: int = _cell(x, y + 1) if (y + 1 < G.Rows) else G.Tile.SOLID
		if below >= G.Tile.LADDER:
			return y
		y += 1
	return G.Rows - 1

static func _cell(x: int, y: int) -> int:
	if x < 0 or x >= G.Columns or y < 0 or y >= G.Rows:
		return G.Tile.SOLID
	return G.GAME.GRID[y][x]

static func _is_solid(x: int, y: int) -> bool:
	if x < 0 or x >= G.Columns or y < 0 or y >= G.Rows:
		return true
	var v: int = G.GAME.GRID[y][x]
	return v == G.Tile.BRICKS or v == G.Tile.SOLID or v == G.Tile.HERO or v == G.Tile.BOT

static func _in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < G.Columns and y >= 0 and y < G.Rows
