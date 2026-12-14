extends Area2D
class_name Collectible


@export var points := 50

@onready var visual: Node2D = $Visual
@onready var burst: CPUParticles2D = $Burst

var collected := false


func _ready() -> void:
	add_to_group("collectible")
	body_entered.connect(_on_body_entered)

	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(visual, "position:y", -8.0, 0.7)
	bob.tween_property(visual, "position:y", 8.0, 0.7)
	bob.custom_step(randf() * 1.4)


func _on_body_entered(body: Node2D) -> void:
	if collected or not LevelUtils.is_player(body):
		return
	collected = true

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.on_scrap_collected(points)

	burst.emitting = true

	var pickup := create_tween().set_parallel(true)
	pickup.tween_property(visual, "scale", Vector2(2.0, 2.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pickup.tween_property(visual, "modulate:a", 0.0, 0.2)
	pickup.chain().tween_interval(burst.lifetime)
	pickup.chain().tween_callback(queue_free)
