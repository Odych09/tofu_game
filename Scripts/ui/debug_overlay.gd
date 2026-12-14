extends CanvasLayer

const STATE_NAMES := ["NORMAL", "SLIDING", "CROUCHING", "ZIPLINING"]
const TIER_NAMES := ["NORMAL", "FAST", "INSANE"]

@onready var info_label: Label = %InfoLabel


func _process(_delta: float) -> void:
	if not visible:
		return
	var text := "FPS  %d" % Engine.get_frames_per_second()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		text += "\nSPEED  %d" % int(player.velocity.length())
		text += "\nSTATE  %s" % STATE_NAMES[player.state]
		text += "\nTIER  %s" % TIER_NAMES[player.speed_tier]
	info_label.text = text
