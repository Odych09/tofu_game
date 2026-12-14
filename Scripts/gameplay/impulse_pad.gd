extends Area2D

enum Mode {
	IMPULSE, # Adds "force" to the player's velocity, like an explosion.
	LAUNCH, # Sets the player's velocity to "force", like a cannon.
	BOUNCE, # Calls bounce_off_enemy(), like stomping on an enemy. Ignores "force".
}

@export var mode := Mode.IMPULSE
@export var force := Vector2(-2200.0, -500.0)
@export var keep_horizontal_speed := true
@export var input_lock_time := 0.15


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("add_impulse"):
		return

	match mode:
		Mode.IMPULSE:
			body.add_impulse(force, input_lock_time)
		Mode.LAUNCH:
			var launch_velocity := force
			if keep_horizontal_speed:
				launch_velocity.x += body.velocity.x
			body.launch(launch_velocity, input_lock_time)
		Mode.BOUNCE:
			body.bounce_off_enemy()
