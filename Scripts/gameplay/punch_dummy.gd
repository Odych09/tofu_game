extends CharacterBody2D
class_name PunchDummy

@export var health := 1.5
@export var knockback_speed := 1500.0
@export var points := 150

@onready var visual: Node2D = $Visual
@onready var debris: CPUParticles2D = $Debris

var is_knocked_out := false
var flash_tween: Tween


func _physics_process(delta: float) -> void:
	velocity.y += 2400.0 * delta
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	move_and_slide()


func take_punch(power: float, direction: Vector2, puncher) -> bool:
	if is_knocked_out:
		return false

	health -= power
	velocity = direction * knockback_speed * (0.5 + 0.5 * minf(power, 1.5)) + Vector2(0.0, -350.0)

	if flash_tween:
		flash_tween.kill()
	visual.modulate = Color(3.0, 3.0, 3.0, 1.0)
	visual.scale = Vector2(1.3, 0.75)
	flash_tween = create_tween().set_parallel(true)
	flash_tween.tween_property(visual, "modulate", Color.WHITE, 0.2)
	flash_tween.tween_property(visual, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if health <= 0.0:
		knock_out()
	return true


func knock_out() -> void:
	is_knocked_out = true

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.register_action("KNOCKOUT", points)

	debris.reparent(get_parent())
	debris.global_position = global_position + Vector2(0.0, -40.0)
	debris.emitting = true
	get_tree().create_timer(debris.lifetime + 0.2).timeout.connect(debris.queue_free)
	queue_free()
