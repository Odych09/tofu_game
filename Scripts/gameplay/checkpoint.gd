extends Area2D
class_name Checkpoint

@onready var sprite: Sprite2D = $sprite

var is_active := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if is_active or not LevelUtils.is_player(body):
		return
	is_active = true

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.set_checkpoint(global_position)

	sprite.scale = Vector2(1.0, 1.0)
	var light_up := create_tween().set_parallel(true)

	light_up.tween_property(sprite, "scale", Vector2(0.8,0.8), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
