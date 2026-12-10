# Run with: godot --headless --path . --script res://tests/gold_sparkles_test.gd
extends SceneTree

var failures:int = 0

func check(condition:bool, message:String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var service:GoldSparkles = GoldSparkles.new()
	var gold:Node2D = Node2D.new()
	root.add_child(service)
	root.add_child(gold)
	service.register_source(gold)
	service.register_source(gold)
	check(service.sources.size() == 1, "A source must not be registered twice")
	service.sources[0].timer = 0.0
	service._process(0.01)
	check(service.sparks.size() == 2, "A visible pile must produce two sparks")
	gold.free()
	# Both update and drawing must tolerate the source having disappeared.
	service._draw()
	service._process(0.01)
	check(service.sources.is_empty() and service.sparks.is_empty(), "Freed piles and their sparks must be removed")
	var queued:Node2D = Node2D.new()
	root.add_child(queued)
	service.register_source(queued)
	queued.queue_free()
	service._process(0.01)
	check(service.sources.is_empty(), "A queued-for-deletion source must be removed")
	service.free()
	if failures == 0:
		print("Gold sparkle tests passed")
	quit(1 if failures else 0)
