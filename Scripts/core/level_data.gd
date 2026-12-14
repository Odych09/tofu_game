class_name LevelData
extends Resource

@export var display_name := "NEW LEVEL"
@export_file("*.tscn") var scene_path := ""
@export var tint := Color(0.3, 0.3, 0.35)
@export var thumbnail: Texture2D
@export var debug_only := false


func is_playable() -> bool:
	return scene_path != ""
