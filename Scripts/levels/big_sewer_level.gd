extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	player.collision_shape.disabled = true
	animation_player.play("intro")
	await  animation_player.animation_finished
	player.collision_shape.disabled = false
