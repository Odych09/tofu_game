class_name PlayerCheats
extends Node

@export var rainbow_material: ShaderMaterial

var player: CharacterBody2D


func _ready() -> void:
	player = get_parent() as CharacterBody2D
	if player == null:
		return
	Cheats.cheat_changed.connect(on_cheat_changed)
	apply_rainbow.call_deferred(Cheats.is_active(&"tofu"))


func on_cheat_changed(id: StringName, is_on: bool) -> void:
	if id == &"tofu":
		apply_rainbow(is_on)


func apply_rainbow(is_on: bool) -> void:
	player.sprite.material = rainbow_material if is_on else null
	if player.punch_sprite != null:
		player.punch_sprite.material = rainbow_material if is_on else null
