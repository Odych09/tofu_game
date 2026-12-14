extends Node2D
## Plays its AnimationPlayer once and removes itself.


func _ready() -> void:
	var animation_player: AnimationPlayer = $AnimationPlayer
	animation_player.animation_finished.connect(func(_name: StringName) -> void: queue_free())
	animation_player.play(&"play")
