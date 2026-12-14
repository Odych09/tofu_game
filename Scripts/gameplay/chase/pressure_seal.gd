extends StaticBody2D
class_name PressureSeal

@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var label: Label = $Label
@onready var animation: AnimationPlayer = $AnimationPlayer


func show_remaining(count: int) -> void:
	label.text = "SEALED\n%d LEFT" % count


func open() -> void:
	shape.set_deferred("disabled", true)
	label.text = "OPEN"
	animation.play(&"open")
