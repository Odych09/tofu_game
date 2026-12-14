class_name BattleSfx
extends Node
## Each child is an AudioStreamPlayer named after a sound in PascalCase (MenuMove, Hurt, TrapSnap...).
## Drop a different stream onto a child to replace that sound.


func play(sound: StringName, pitch := 1.0) -> void:
	var player := get_node_or_null(NodePath(String(sound).to_pascal_case())) as AudioStreamPlayer
	if player == null:
		push_warning("BattleSfx: no sound called %s" % sound)
		return
	player.pitch_scale = pitch
	player.play()
