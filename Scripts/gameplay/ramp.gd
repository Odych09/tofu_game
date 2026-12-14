@tool
extends StaticBody2D
class_name Ramp

# The node position is the bottom-left corner of the slope.
# A positive rise climbs to the right, a negative rise drops to the right.
@export var run := 600.0:
	set(value):
		run = value
		update_ramp()
@export var rise := 240.0:
	set(value):
		rise = value
		update_ramp()
@export var base_color := Color(0.36, 0.3, 0.4, 1.0):
	set(value):
		base_color = value
		update_ramp()

@onready var collision: CollisionPolygon2D = $CollisionPolygon2D
@onready var visual: Polygon2D = $Visual


func _ready() -> void:
	update_ramp()


func update_ramp() -> void:
	if not is_node_ready():
		return

	var points := PackedVector2Array([Vector2.ZERO, Vector2(run, -rise), Vector2(run, 0.0)])
	if rise < 0.0:
		points = PackedVector2Array([Vector2(0.0, rise), Vector2(run, 0.0), Vector2.ZERO])

	collision.polygon = points
	visual.polygon = points
	visual.color = base_color
