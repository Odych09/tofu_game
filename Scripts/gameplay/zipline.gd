@tool
extends Area2D
class_name Zipline



@export var cable_color := Color(0.85, 0.85, 0.9, 1.0)
@export var cable_width := 6.0

@onready var start_marker: Marker2D = $Start
@onready var end_marker: Marker2D = $End
@onready var cable: Line2D = $Cable
@onready var grab_shape: CollisionShape2D = $GrabShape
@onready var start_post: ColorRect = $StartPost
@onready var end_post: ColorRect = $EndPost


func _ready() -> void:
	update_line()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		update_line()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	for body in get_overlapping_bodies():
		if body.has_method("try_grab_zipline"):
			body.try_grab_zipline(start_marker.global_position, end_marker.global_position)


func update_line() -> void:
	var start := start_marker.position
	var end := end_marker.position

	cable.points = PackedVector2Array([start, end])
	cable.default_color = cable_color
	cable.width = cable_width

	var segment := grab_shape.shape as SegmentShape2D
	if segment:
		segment.a = start
		segment.b = end

	start_post.position = start - start_post.size / 2.0
	end_post.position = end - end_post.size / 2.0
