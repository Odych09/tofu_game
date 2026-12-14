@tool
extends Area2D
class_name Zipline

@export var cable_color := Color(0.85, 0.85, 0.9, 1.0)
@export var cable_width := 6.0
@export var start_pos := Vector2.ZERO
@export var end_pos := Vector2(1200.0, 300.0)

@export_group("Cable Feel")
@export_range(0.0, 100.0, 1.0) var cable_sag := 14.0
@export_range(0.0, 100.0, 1.0) var rider_sag := 18.0
@export_range(0.05, 0.5, 0.01) var rider_sag_width := 0.2
@export_range(8, 48, 1) var cable_point_count := 24
@export var cable_wobble_decay := 24.0

@onready var start_marker: Marker2D = $Start
@onready var end_marker: Marker2D = $End
@onready var cable: Line2D = $Cable
@onready var grab_shape: CollisionShape2D = $GrabShape
@onready var start_post: TextureRect = $StartPost
@onready var end_post: TextureRect = $EndPost

var rider_progress := -1.0
var cable_wobble := 0.0
var wobble_phase := 0.0


func _ready() -> void:
	# The per-frame update below is only for editing the cable in the editor.
	set_process(Engine.is_editor_hint())
	start_marker.position = start_pos
	end_marker.position = end_pos
	update_line()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		start_marker.position = start_pos
		end_marker.position = end_pos
		update_line()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if cable_wobble > 0.1:
		wobble_phase += delta * 18.0
		cable_wobble = move_toward(cable_wobble, 0.0, cable_wobble_decay * delta)
		update_line()

	for body in get_overlapping_bodies():
		if body.has_method("try_grab_zipline"):
			body.try_grab_zipline(start_marker.global_position, end_marker.global_position, self)


func set_rider(progress: float) -> void:
	rider_progress = clampf(progress, 0.0, 1.0)
	update_line()


func clear_rider() -> void:
	rider_progress = -1.0
	cable_wobble = maxf(cable_wobble, 14.0)
	wobble_phase = 0.0
	update_line()


func get_rider_position(progress: float, hang_distance: float) -> Vector2:
	return get_cable_point(progress) + Vector2.DOWN * hang_distance


func get_cable_point(progress: float) -> Vector2:
	var t := clampf(progress, 0.0, 1.0)
	var point := start_marker.position.lerp(end_marker.position, t)
	point.y += sag_at(t)
	return to_global(point)


func sag_at(progress: float) -> float:
	var t := clampf(progress, 0.0, 1.0)
	var natural_sag := cable_sag * sin(PI * t)
	var load_sag := 0.0

	if rider_progress >= 0.0:
		var distance := absf(t - rider_progress) / rider_sag_width
		var influence := clampf(1.0 - distance, 0.0, 1.0)
		influence = influence * influence * (3.0 - 2.0 * influence)
		load_sag = rider_sag * influence * sin(PI * t)

	var wave := 0.0
	if cable_wobble > 0.1:
		wave = sin(wobble_phase + t * PI * 5.0) * cable_wobble * sin(PI * t)

	return natural_sag + load_sag + wave


func update_line() -> void:
	var start := start_marker.position
	var end := end_marker.position
	var points := PackedVector2Array()
	var segment_count := maxi(cable_point_count, 2)

	for i in range(segment_count + 1):
		var t := float(i) / float(segment_count)
		var point := start.lerp(end, t)
		point.y += sag_at(t)
		points.append(cable.to_local(to_global(point)))

	cable.points = points
	cable.default_color = cable_color
	cable.width = cable_width

	var grab_capsule := grab_shape.shape as CapsuleShape2D
	if grab_capsule:
		var line := end - start
		grab_shape.position = (start + end) * 0.5
		grab_shape.rotation = line.angle() - PI / 2.0
		grab_capsule.height = line.length() + grab_capsule.radius * 2.0

	start_post.position = start - start_post.size / 2.0
	end_post.position = end - end_post.size / 2.0
