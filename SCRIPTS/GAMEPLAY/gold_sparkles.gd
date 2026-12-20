# One drawing/animation service for all gold glints and dust: piles in
# the room, the player's dust trail after the last pile is gone, and the
# winner shake-off on the tally screen. No per-spark nodes - pooled
# spark dictionaries with garbage collection on expiry, so the server
# lives for the whole game session and simply stops when hidden.
class_name GoldSparkles
extends Node2D

const DOT:Texture2D = preload("res://ASSETS/EFFECTS/Golden_dot_B.png")
const STAR:Texture2D = preload("res://ASSETS/EFFECTS/Tinkle_star.png")
const RADIUS:float = 6.0
# The hero's dust trail spreads twice as wide as a pile and spawns at
# his position a few frames back in strict quarter-second pulses - one
# glint at a time, four a second: the wake is behind him while he runs
# and on him while he stands, whatever the camera does.
const TRAIL_RADIUS:float = 12.0
const TRAIL_HISTORY:int = 12
# Random spawn offset of the shake-off particles, in pixels.
const SHAKE_SPREAD:float = 6.0
# Star field for the level intros: the two glint types of the game room
# - big Golden_dot_B (four frames) and small Tinkle_star (two frames).
# The small glint's animation runs four times slower than the big one's
# and on top of it the small star twinkles - it drops out of sight and
# comes back on a short interval.
# The sky keeps a fixed population - four big and six small - and starts
# fully distributed, as if the effect had been flying for a while.
const STAR_MARGIN:float = 12.0
const STAR_BIG_COUNT:int = 4
const STAR_SMALL_COUNT:int = 6
const STAR_BIG_SPEED:Vector2 = Vector2(40.0, 70.0)
const STAR_SMALL_SPEED:Vector2 = Vector2(65.0, 110.0)
const STAR_BIG_FRAME:float = 0.11
const STAR_SMALL_FRAME:float = 0.44
# Extra twinkle on top of the animation: the small star drops out of
# sight and returns with a short interval between the states.
const STAR_SMALL_BLINK:float = 0.11
# The trail glint pulse: strict intervals, one particle per pulse.
const TRAIL_INTERVAL:float = 0.25
const FRAME_SECONDS:float = 0.065
# All-gold celebration: twelve glints burst out of the hero himself and
# slide back in, again and again while the room is clear. The four clock
# quarters carry the big glint (12, 3, 6 and 9 o'clock), the eight slots
# in between the small twinkling one. The ring is 24px wide and rides
# along with the hero, so "all piles are gone - head for the exit" reads
# even with the music switched off.
const BURST_COUNT:int = 12
const BURST_RADIUS:float = 24.0
# The celebration plays exactly ONCE: out, a beat on the rim, back in. It is
# not tied to the melody and never repeats - one clear "all piles are gone".
const BURST_OUT:float = 0.5
const BURST_RIM:float = 0.45
const BURST_IN:float = 0.55
const BURST_CYCLE:float = BURST_OUT + BURST_RIM + BURST_IN
# The glints die out this far from the hero (a fraction of the ring), so
# they never pop out on his body when the inward slide ends.
const BURST_FADE_INNER:float = 0.25
# A character node sits at the CENTRE of its cell (the sprite is drawn
# centred on it), so the ring needs no offset at all.
const BURST_CENTER:Vector2 = Vector2.ZERO
const SHAKE_GRAVITY:float = 130.0
const SHAKE_LIFT:float = 6.0
var sources:Array[Dictionary] = []
var sparks:Array[Dictionary] = []
# The player dust trail and the winner shake-off emitter; both collect
# themselves when their node disappears.
var trail_ref:WeakRef = null
var trail_timer:float = 0.0
var trail_kind:int = 0
var trail_history:Array[Vector2] = []
var shake_ref:WeakRef = null
var shake_timer:float = 0.0
# Star field mode (level intro): stars live in screen coordinates and
# rise from below the window to above it. The window size is cached and
# refreshed by the viewport's size_changed signal - no per-frame calls.
var starfield:bool = false
var view_size:Vector2 = Vector2(1152, 648)
# A star field may also live in the node's own coordinates over a fixed
# area instead of the whole window: the congratulations room is a small
# window into a big canvas, and its stars have to fill that window.
var star_area:Vector2 = Vector2.ZERO
# All-gold burst state: the centre it hangs on and its running clock. The
# clock runs to BURST_CYCLE once and the effect ends there.
var burst_ref:WeakRef = null
var burst_time:float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 1100
	view_size = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	view_size = get_viewport_rect().size

func register_source(source:Node2D) -> void:
	for item:Dictionary in sources:
		var source_ref:WeakRef = item.source
		if source_ref.get_ref() == source:
			return
	sources.append({"source": weakref(source), "timer": randf_range(0.1, 0.7)})

# The hero sheds gold dust once the piles are gone: two glints stay at
# each spot he passes, forming a short sparse trail behind him.
func set_player_trail(player:Node2D) -> void:
	trail_ref = weakref(player) if is_instance_valid(player) else null
	trail_timer = 0.0
	trail_kind = 0
	trail_history.clear()
	if trail_ref != null:
		trail_history.append(player.global_position)

# Ballistic dust from the winner shake-off animation: thrown up-left
# like anvil sparks while gravity pulls them down and they fade away.
func set_shake_emitter(source:Node2D) -> void:
	shake_ref = weakref(source) if is_instance_valid(source) else null
	shake_timer = randf_range(0.05, 0.2)

# All piles collected: the celebration ring around the hero. It follows
# him, repeats while it lives and stops by itself.
func set_gold_burst(center:Node2D) -> void:
	burst_ref = weakref(center) if is_instance_valid(center) else null
	burst_time = 0.0
	queue_redraw()

func stop_gold_burst() -> void:
	burst_ref = null
	burst_time = 0.0
	queue_redraw()

# Drop every source and spark (level rebuild, menu exit).
func clear_sparks() -> void:
	sources.clear()
	sparks.clear()
	trail_ref = null
	shake_ref = null
	burst_ref = null
	burst_time = 0.0
	starfield = false
	# The canvas keeps the last frame otherwise: redraw to erase.
	queue_redraw()

# Star field mode for the black intro screen: small stars rise from
# below the window to above it, as if the view were flying down. Pre-seeds
# the sky so the stars are already in flight when the fade reveals it.
func set_starfield(active:bool, area:Vector2 = Vector2.ZERO) -> void:
	var wanted_area:Vector2 = area if active else Vector2.ZERO
	if starfield == active and star_area == wanted_area:
		return
	starfield = active
	star_area = wanted_area
	for i:int in range(sparks.size() - 1, -1, -1):
		if sparks[i].get("mode", 0) == 3:
			sparks.remove_at(i)
	if active:
		var span:float = _star_field_size().y
		for index:int in STAR_BIG_COUNT:
			sparks.append(_make_star(randf_range(-STAR_MARGIN, span + STAR_MARGIN), 0))
		for index:int in STAR_SMALL_COUNT:
			sparks.append(_make_star(randf_range(-STAR_MARGIN, span + STAR_MARGIN), 1))
	queue_redraw()

# Window-sized sky by default, the given area inside a node otherwise.
func _star_field_size() -> Vector2:
	return star_area if star_area != Vector2.ZERO else view_size

func _make_star(y:float, kind:int) -> Dictionary:
	var range_speed:Vector2 = STAR_BIG_SPEED if kind == 0 else STAR_SMALL_SPEED
	var anim:float = STAR_BIG_FRAME if kind == 0 else STAR_SMALL_FRAME
	return {"mode": 3, "pos": Vector2(randf_range(0.05, 0.95) * _star_field_size().x, y), "speed": randf_range(range_speed.x, range_speed.y), "anim": anim, "kind": kind, "age": 0.0}

func _process(delta:float) -> void:
	if not is_visible_in_tree():
		# Idle at the menu: drop everything instead of holding it.
		if not sources.is_empty() or not sparks.is_empty() or trail_ref != null or shake_ref != null:
			clear_sparks()
		return
	var had_sparks:bool = not sparks.is_empty()
	for i:int in range(sources.size() - 1, -1, -1):
		var item:Dictionary = sources[i]
		var source_ref:WeakRef = item.source
		var source:Node2D = source_ref.get_ref() as Node2D
		if not is_instance_valid(source) or source.is_queued_for_deletion():
			sources.remove_at(i)
			continue
		if not source.is_visible_in_tree():
			continue
		item.timer -= delta
		if item.timer <= 0.0:
			item.timer = randf_range(0.45, 1.0)
			# Two simultaneous glints per pile, one of each kind.
			for kind:int in 2:
				var angle:float = randf_range(0.0, TAU)
				var distance:float = RADIUS * sqrt(randf())
				sparks.append({"mode": 0, "source": source_ref, "offset": Vector2(cos(angle), sin(angle)) * distance, "kind": kind, "age": 0.0})
	if trail_ref != null:
		var player:Node2D = trail_ref.get_ref() as Node2D
		if not is_instance_valid(player) or player.is_queued_for_deletion() or not player.is_visible_in_tree():
			trail_ref = null
		else:
			var player_pos:Vector2 = player.global_position
			trail_history.append(player_pos)
			if trail_history.size() > TRAIL_HISTORY:
				trail_history.remove_at(0)
			trail_timer -= delta
			if trail_timer <= 0.0:
				# Strict pulse: one glint per quarter second (four a
				# second), the timer keeps its phase instead of drifting.
				trail_timer += TRAIL_INTERVAL
				# Frozen where it spawned - at the hero's position a few
				# frames back, so the glint finishes its animation in his
				# wake: behind him while he runs, on him while he stands,
				# whatever the camera does. Kinds alternate each pulse.
				var center:Vector2 = trail_history[0]
				trail_kind = 1 - trail_kind
				var angle:float = randf_range(0.0, TAU)
				var distance:float = TRAIL_RADIUS * sqrt(randf())
				sparks.append({"mode": 1, "pos": center + Vector2(cos(angle), sin(angle)) * distance, "kind": trail_kind, "age": 0.0})
	if shake_ref != null:
		var emitter:Node2D = shake_ref.get_ref() as Node2D
		if not is_instance_valid(emitter) or emitter.is_queued_for_deletion() or not emitter.is_visible_in_tree():
			shake_ref = null
		else:
			shake_timer -= delta
			if shake_timer <= 0.0:
				# Four to six sparks a second, thrown up and to the left
				# over the whole quadrant at random angles, like sparks
				# off an anvil; the spawn point also wanders a little.
				shake_timer = randf_range(0.16, 0.25)
				var angle:float = randf_range(PI + 0.05, 1.5 * PI - 0.05)
				var speed:float = randf_range(25.0, 65.0)
				var scatter:float = SHAKE_SPREAD * sqrt(randf())
				var scatter_angle:float = randf_range(0.0, TAU)
				sparks.append({"mode": 2, "pos": emitter.global_position + Vector2(0.0, -SHAKE_LIFT) + Vector2(cos(scatter_angle), sin(scatter_angle)) * scatter, "vel": Vector2(cos(angle), sin(angle)) * speed, "kind": randi_range(0, 1), "age": 0.0, "life": randf_range(0.6, 1.0)})
	if burst_ref != null:
		var burst_center:Node2D = burst_ref.get_ref() as Node2D
		if not is_instance_valid(burst_center) or burst_center.is_queued_for_deletion() or not burst_center.is_visible_in_tree():
			burst_ref = null
			burst_time = 0.0
		else:
			burst_time += delta
			# One pass and it is over - no second round.
			if burst_time >= BURST_CYCLE:
				burst_ref = null
				burst_time = 0.0
	for i:int in range(sparks.size() - 1, -1, -1):
		var spark:Dictionary = sparks[i]
		spark.age += delta
		var mode:int = spark.get("mode", 0)
		if mode == 2:
			spark.pos += spark.vel * delta
			spark.vel.y += SHAKE_GRAVITY * delta
			if spark.age >= spark.life:
				sparks.remove_at(i)
			continue
		if mode == 3:
			spark.pos.y -= spark.speed * delta
			if spark.pos.y < -STAR_MARGIN:
				# Fixed population: the star restarts below the view.
				sparks[i] = _make_star(_star_field_size().y + STAR_MARGIN, spark.kind)
			continue
		if mode == 0:
			var source_ref:WeakRef = spark.source
			var source:Node2D = source_ref.get_ref() as Node2D
			if not is_instance_valid(source) or source.is_queued_for_deletion() or not source.is_visible_in_tree():
				sparks.remove_at(i)
				continue
		var count:int = 4 if spark.kind == 0 else 2
		if spark.age >= count * FRAME_SECONDS:
			sparks.remove_at(i)
	# Redraw only while something is on screen (or just left it).
	if had_sparks or not sparks.is_empty() or burst_ref != null:
		queue_redraw()

func _draw() -> void:
	if burst_ref != null:
		var burst_center:Node2D = burst_ref.get_ref() as Node2D
		if is_instance_valid(burst_center) and burst_center.is_visible_in_tree():
			_draw_gold_burst(to_local(burst_center.global_position) + BURST_CENTER)
	# One transform fetch per frame instead of one per star.
	var screen_to_local:Transform2D = (get_viewport().get_canvas_transform() * global_transform).affine_inverse()
	for spark:Dictionary in sparks:
		var kind:int = spark.kind
		var size:int = 13 if kind == 0 else 7
		var texture:Texture2D = DOT if kind == 0 else STAR
		var count:int = 4 if kind == 0 else 2
		var mode:int = spark.get("mode", 0)
		var center:Vector2
		var tint:Color = Color.WHITE
		if mode == 0:
			var source_ref:WeakRef = spark.source
			var source:Node2D = source_ref.get_ref() as Node2D
			if not is_instance_valid(source) or not source.is_visible_in_tree():
				continue
			center = to_local(source.global_position) + spark.offset
		elif mode == 3:
			# Stars live in screen coordinates, fixed to the window - or
			# in this node's own coordinates when it owns a sky area.
			center = spark.pos if star_area != Vector2.ZERO else screen_to_local * spark.pos
		else:
			center = to_local(spark.pos)
			if mode == 2:
				# Fade out over the last stretch of life.
				var fade_in:float = spark.life * 0.45
				tint = Color(1.0, 1.0, 1.0, clampf((spark.life - spark.age) / fade_in, 0.0, 1.0))
		var frame:int
		if mode == 3:
			# Each star type loops its own glint at its own tempo.
			frame = int(spark.age / spark.get("anim", FRAME_SECONDS)) % count
			# The small star twinkles on top of its animation: a separate
			# visibility flag flips with a short interval.
			if kind == 1 and int(spark.age / STAR_SMALL_BLINK) % 2 == 1:
				continue
		else:
			frame = mini(int(spark.age / FRAME_SECONDS), count - 1)
		draw_texture_rect_region(texture, Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size)), Rect2(frame * size, 0, size, size), tint)

# One frame of the celebration ring: the fast burst slows into the rim,
# the glints start to fade just before touching it, then slide smoothly
# back and vanish well before the hero's centre. Small glints twinkle on
# top of their own looping animation.
func _draw_gold_burst(center:Vector2) -> void:
	var phase:float = burst_time
	var twinkle:bool = int(burst_time / STAR_SMALL_BLINK) % 2 == 1
	for index:int in BURST_COUNT:
		# 12 o'clock first, then clockwise: index 0, 3, 6 and 9 of twelve
		# fall on the quarters and carry the big glint.
		var angle:float = -PI * 0.5 + TAU * float(index) / float(BURST_COUNT)
		var big:bool = index % 3 == 0
		var radius:float = BURST_RADIUS
		var alpha:float = 1.0
		if phase < BURST_OUT:
			var out_k:float = phase / BURST_OUT
			radius = BURST_RADIUS * (1.0 - pow(1.0 - out_k, 3.0))
			if out_k > 0.8:
				# Already fading as the rim is reached.
				alpha = lerpf(1.0, 0.75, (out_k - 0.8) / 0.2)
		elif phase < BURST_OUT + BURST_RIM:
			var rim_k:float = (phase - BURST_OUT) / BURST_RIM
			radius = BURST_RADIUS
			alpha = lerpf(0.75, 0.7, rim_k)
		else:
			var in_k:float = (phase - BURST_OUT - BURST_RIM) / BURST_IN
			var eased:float = in_k * in_k * (3.0 - 2.0 * in_k)
			radius = BURST_RADIUS * (1.0 - eased)
			var alive:float = clampf((radius / BURST_RADIUS - BURST_FADE_INNER) / (1.0 - BURST_FADE_INNER), 0.0, 1.0)
			alpha = 0.7 * alive
		if not big and twinkle:
			alpha *= 0.3
		if alpha <= 0.01:
			continue
		var size:int = 13 if big else 7
		var texture:Texture2D = DOT if big else STAR
		var count:int = 4 if big else 2
		var frame:int = int(burst_time / FRAME_SECONDS) % count
		var position:Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		draw_texture_rect_region(texture, Rect2(position - Vector2(size, size) / 2.0, Vector2(size, size)), Rect2(frame * size, 0, size, size), Color(1.0, 1.0, 1.0, alpha))
