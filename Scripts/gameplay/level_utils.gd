extends RefCounted
class_name LevelUtils

static func is_player(body: Node) -> bool:
	return body.has_method("add_impulse") and body.has_method("refresh_punch")


static func attach_punch(player: Node) -> void:
	if player.has_node("PunchController"):
		return
	var punch_scene := load("res://Scenes/entities/punch.tscn") as PackedScene
	player.add_child(punch_scene.instantiate())


static func get_manager(tree: SceneTree) -> LevelManager:
	return tree.get_first_node_in_group("level_manager") as LevelManager


static func set_player_frozen(player: CharacterBody2D, is_frozen: bool) -> void:
	if player == null:
		return
	if is_frozen:
		player.velocity = Vector2.ZERO
	player.process_mode = Node.PROCESS_MODE_DISABLED if is_frozen else Node.PROCESS_MODE_INHERIT
