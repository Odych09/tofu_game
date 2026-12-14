extends Npc
## The mouse at the end of the city starts the Ravioli encounter.

const BATTLE_SCENE_PATH := "res://Scenes/battle/ravioli_battle.tscn"

var _battle_started := false


func _ready() -> void:
	prompt_text = "FIGHT"
	super._ready()


func talk(_player: Node2D) -> void:
	if _battle_started:
		return
	_battle_started = true
	talked.emit()
	interact_zone.prompt.hide_prompt()
	interact_zone.set_deferred("monitoring", false)
	await ScreenWipe.go_to(get_tree(), BATTLE_SCENE_PATH)
