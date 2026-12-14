class_name BattleBox
extends Node2D
## The white-bordered box. The node sits at the bottom centre of the box so it can grow upwards.

const BORDER := 8.0
const REST_SIZE := Vector2(1100, 300)

@export var size := REST_SIZE:
	set(value):
		size = value
		queue_redraw()


func get_inner_rect() -> Rect2:
	var outer := Rect2(global_position - Vector2(size.x * 0.5, size.y), size)
	return outer.grow(-BORDER)


func resize_to(new_size: Vector2, duration := 0.35) -> void:
	var tween := create_tween()
	tween.tween_property(self, "size", new_size, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished


func reset_size(duration := 0.35) -> void:
	await resize_to(REST_SIZE, duration)


func _draw() -> void:
	var outer := Rect2(Vector2(-size.x * 0.5, -size.y), size)
	draw_rect(outer, Color.BLACK)
	draw_rect(outer, Color.WHITE, false, BORDER * 2.0)
