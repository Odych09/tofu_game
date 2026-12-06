extends Area2D
## Test helper for the player controller. Stands in for an enemy, explosion or launcher
## so you can try knockback, launches and bounces without building a combat system.
## Touch it with the player to trigger it.

enum Mode {
	IMPULSE, # Adds "force" to the player's velocity, like an explosion.
	LAUNCH, # Sets the player's velocity to "force", like a cannon.
	BOUNCE, # Calls bounce_off_enemy(), like stomping on an enemy. Ignores "force".
}

@export var mode := Mode.IMPULSE
## Pixels per second. Negative x pushes left, negative y pushes up.
@export var force := Vector2(-2200.0, -500.0)
## How long the player can't steer sideways after being hit.
@export var input_lock_time := 0.15


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	# The floor and walls also enter this area, only the player has these methods.
	if not body.has_method("add_impulse"):
		return

	match mode:
		Mode.IMPULSE:
			body.add_impulse(force, input_lock_time)
		Mode.LAUNCH:
			body.launch(force, input_lock_time)
		Mode.BOUNCE:
			body.bounce_off_enemy()
