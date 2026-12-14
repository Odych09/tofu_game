@tool
extends StaticBody2D
class_name Block

@export var size := Vector2(400.0, 80.0):
	set(value):
		size = value
		update_block()
@export var base_color := Color(0.16, 0.12, 0.13, 1.0):
	set(value):
		base_color = value
		update_block()
@export var edge_color := Color(1.0, 0.82, 0.12, 1.0):
	set(value):
		edge_color = value
		update_block()
@export_range(0.0, 1.0) var wear := 0.6:
	set(value):
		wear = value
		update_block()

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $Visual


func _ready() -> void:
	update_block()


func update_block() -> void:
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
		shader_material.set_shader_parameter("wear", wear)
