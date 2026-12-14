@tool
extends AnimatableBody2D
class_name MovingPlatform

@export var size := Vector2(240.0, 36.0):
	set(value):
		size = value
		update_platform()
@export var travel := Vector2(500.0, 0.0)
@export var duration := 2.0
@export var pause := 0.4
@export var base_color := Color(0.16, 0.12, 0.13, 1.0):
	set(value):
		base_color = value
		update_platform()
@export var edge_color := Color(1.0, 0.45, 0.08, 1.0):
	set(value):
		edge_color = value
		update_platform()

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $Visual


func _ready() -> void:
	update_platform()
	if Engine.is_editor_hint():
		return

	var start_position := position
	var far_position := start_position + travel

	var tween := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", far_position, duration)
	tween.tween_interval(pause)
	tween.tween_property(self, "position", start_position, duration)
	tween.tween_interval(pause)


func update_platform() -> void:
	if not is_node_ready():
		return

	var rectangle := collision.shape as RectangleShape2D
	if rectangle:
		rectangle.size = size
	collision.position = size / 2.0

	visual.size = size
	visual.position = Vector2.ZERO

	var shader_material := visual.material as ShaderMaterial
	if shader_material:
		shader_material.set_shader_parameter("base_color", base_color)
		shader_material.set_shader_parameter("edge_color", edge_color)
