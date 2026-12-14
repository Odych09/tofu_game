class_name DialogueRunner
extends RefCounted

const RELEASE_DELAY := 0.25


static func run(host: Node, dialogue_path: String, start_label := "") -> void:
	if DialFox.is_active or not DialFox.start(dialogue_path, start_label):
		return
	var tree := host.get_tree()
	var player := tree.get_first_node_in_group("player") as CharacterBody2D
	LevelUtils.set_player_frozen(player, true)
	await DialFox.dialogue_finished
	await tree.create_timer(RELEASE_DELAY).timeout
	LevelUtils.set_player_frozen(player, false)
