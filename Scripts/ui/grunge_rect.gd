@tool
extends ColorRect
class_name GrungeRect

@export var grunge_seed := 0.0:
	set(value):
		grunge_seed = value
		update_shader()


func _ready() -> void:
	resized.connect(update_shader)
	if grunge_seed == 0.0 and not Engine.is_editor_hint():
		grunge_seed = float(absi(hash(str(get_path()))) % 1000)
	update_shader()


func update_shader() -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("rect_size", size)
	shader_material.set_shader_parameter("seed", grunge_seed)
