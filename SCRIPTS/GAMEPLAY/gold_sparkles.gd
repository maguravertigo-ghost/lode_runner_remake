# One drawing/animation service for all gold piles; no per-spark nodes.
class_name GoldSparkles
extends Node2D

const DOT:Texture2D = preload("res://ASSETS/EFFECTS/Golden_dot_B.png")
const STAR:Texture2D = preload("res://ASSETS/EFFECTS/Tinkle_star.png")
const RADIUS:float = 6.0
const FRAME_SECONDS:float = 0.065
var sources:Array[Dictionary] = []
var sparks:Array[Dictionary] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 1100

func register_source(source:Node2D) -> void:
	for item:Dictionary in sources:
		var source_ref:WeakRef = item.source
		if source_ref.get_ref() == source:
			return
	sources.append({"source": weakref(source), "timer": randf_range(0.1, 0.7)})

func _process(delta:float) -> void:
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
				sparks.append({"source": source_ref, "offset": Vector2(cos(angle), sin(angle)) * distance, "kind": kind, "age": 0.0})
	for i:int in range(sparks.size() - 1, -1, -1):
		var spark:Dictionary = sparks[i]
		var source_ref:WeakRef = spark.source
		var source:Node2D = source_ref.get_ref() as Node2D
		if not is_instance_valid(source) or source.is_queued_for_deletion() or not source.is_visible_in_tree():
			sparks.remove_at(i)
			continue
		spark.age += delta
		var count:int = 4 if spark.kind == 0 else 2
		if spark.age >= count * FRAME_SECONDS:
			sparks.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for spark:Dictionary in sparks:
		var source_ref:WeakRef = spark.source
		var source:Node2D = source_ref.get_ref() as Node2D
		if not is_instance_valid(source) or not source.is_visible_in_tree():
			continue
		var kind:int = spark.kind
		var size:int = 13 if kind == 0 else 7
		var texture:Texture2D = DOT if kind == 0 else STAR
		var frame:int = int(spark.age / FRAME_SECONDS)
		var center:Vector2 = to_local(source.global_position) + spark.offset
		draw_texture_rect_region(texture, Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size)), Rect2(frame * size, 0, size, size))
