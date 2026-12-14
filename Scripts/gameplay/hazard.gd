@tool
extends Area2D
class_name Hazard

@export var size := Vector2(36.0, 36.0):
	set(value):
		size = value
		update_hazard()

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $Visual


func _ready() -> void:
	update_hazard()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


func update_hazard() -> void:
	if not is_node_ready():
		return

	var rectangle := collision.shape as RectangleShape2D
	if rectangle:
		rectangle.size = size
	collision.position = size / 2.0

	visual.size = size
	visual.position = Vector2.ZERO


func _on_body_entered(body: Node2D) -> void:
	if not LevelUtils.is_player(body):
		return

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.kill_player()
