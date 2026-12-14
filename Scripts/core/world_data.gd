class_name WorldData
extends Resource

@export var display_name := "NEW WORLD"
@export var subtitle := "CHAPTER 1"
@export_multiline var description := ""
@export var tint := Color(0.3, 0.3, 0.35)
@export var thumbnail: Texture2D
@export var debug_only := false
@export var levels: Array[LevelData] = []


func visible_levels() -> Array[LevelData]:
	var result: Array[LevelData] = []
	for level in levels:
		if level.debug_only and not OS.is_debug_build():
			continue
		result.append(level)
	return result


func playable_levels() -> Array[LevelData]:
	var result: Array[LevelData] = []
	for level in visible_levels():
		if level.is_playable():
			result.append(level)
	return result


func is_playable() -> bool:
	return not playable_levels().is_empty()


func cleared_count() -> int:
	var count := 0
	for level in playable_levels():
		if SaveData.get_best(level.scene_path).time >= 0.0:
			count += 1
	return count
