@tool
extends StaticBody2D
class_name Breakable

signal smashed

@export var size := Vector2(60.0, 200.0):
	set(value):
		size = value
		update_breakable()
@export var break_speed := 1500.0
@export var punch_power_needed := 0.3
@export var points := 100
@export var reach := 70.0:
	set(value):
		reach = value
		update_breakable()
@export var base_color := Color(0.35, 0.12, 0.1, 1.0):
	set(value):
		base_color = value
		update_breakable()
@export var edge_color := Color(0.9, 0.13, 0.1, 1.0):
	set(value):
		edge_color = value
		update_breakable()

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $Visual
@onready var reach_area: Area2D = $ReachArea
@onready var reach_shape: CollisionShape2D = $ReachArea/CollisionShape2D
@onready var debris: CPUParticles2D = $Debris


func _ready() -> void:
	update_breakable()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	for body in reach_area.get_overlapping_bodies():
		if LevelUtils.is_player(body) and body.velocity.length() >= break_speed:
			smash(body)
			return


func take_punch(power: float, _direction: Vector2, puncher) -> bool:
	if power < punch_power_needed:
		visual.pivot_offset = visual.size / 2.0
		visual.scale = Vector2(1.06, 1.03)
		create_tween().tween_property(visual, "scale", Vector2.ONE, 0.25) \
				.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return false

	smash(puncher)
	return true


func smash(player) -> void:
	smashed.emit()

	var level := get_parent()
	debris.reparent(level)
	debris.global_position = global_position + size / 2.0
	debris.emitting = true
	get_tree().create_timer(debris.lifetime + 0.2).timeout.connect(debris.queue_free)

	player.refresh_punch()
	player.camera.shake(8.0)
	player.camera.punch_zoom(0.03)

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.on_object_smashed(points)

	queue_free()


func update_breakable() -> void:
	if not is_node_ready():
		return

	var rectangle := collision.shape as RectangleShape2D
	if rectangle:
		rectangle.size = size
	collision.position = size / 2.0

	var reach_rectangle := reach_shape.shape as RectangleShape2D
	if reach_rectangle:
		reach_rectangle.size = size + Vector2(reach, reach) * 2.0
	reach_shape.position = size / 2.0

	visual.size = size
	visual.position = Vector2.ZERO
	debris.position = size / 2.0

	var shader_material := visual.material as ShaderMaterial
	if shader_material:
		shader_material.set_shader_parameter("base_color", base_color)
		shader_material.set_shader_parameter("edge_color", edge_color)
