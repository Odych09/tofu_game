extends Node

@export var cutscene_name: StringName = &"pre_bossfight"
@export_file("*.tscn") var next_scene_path := "res://Scenes/levels/barrel_boss.tscn"


func _ready() -> void:
	await CutscenePlayer.play(cutscene_name)
	if cutscene_name == &"intro":
		SaveData.mark_intro_seen()
	if next_scene_path.is_empty():
		push_error("CutsceneGate: no destination scene was assigned.")
		return
	await ScreenWipe.go_to(get_tree(), next_scene_path)
