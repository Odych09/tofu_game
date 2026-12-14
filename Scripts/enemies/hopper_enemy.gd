class_name HopperEnemy
extends Enemy

@export var hop_speed := 650.0
@export var hop_interval := 1.2

var hop_timer := 0.0


func behave(delta: float) -> void:
	if not is_on_floor():
		return
	velocity.x = 0.0
	hop_timer -= delta
	if hop_timer <= 0.0:
		hop_timer = hop_interval
		velocity.y = -hop_speed
