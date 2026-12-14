extends Area2D
class_name PressureRegulator

signal destroyed(regulator: PressureRegulator)

@export var power_needed := 0.3
@export var points := 500

@onready var core: ColorRect = $Core
@onready var label: Label = $Label
@onready var steam: CPUParticles2D = $Steam
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var shape: CollisionShape2D = $CollisionShape2D

var is_destroyed := false


func _ready() -> void:
	animation.play(&"pulse")


func take_punch(power: float, _direction: Vector2, puncher) -> bool:
	if is_destroyed:
		return false

	if power < power_needed:
		animation.play(&"reject")
		animation.queue(&"pulse")
		return false

	destroy(puncher)
	return true


func destroy(puncher) -> void:
	is_destroyed = true
	shape.set_deferred("disabled", true)
	label.text = "OFFLINE"
	steam.emitting = true
	animation.play(&"destroy")

	puncher.refresh_punch()
	puncher.camera.shake(20.0)
	puncher.camera.punch_zoom(0.06)

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.register_action("REGULATOR DOWN", points)
	destroyed.emit(self)
