class_name LevelCatalog
extends Resource

# Legacy flat list retained for existing code and older save/menu flows.
@export var levels: Array[LevelData] = []

# New grouped world list from the second version.
@export var worlds: Array[WorldData] = []


func visible_worlds() -> Array[WorldData]:
	var result: Array[WorldData] = []
	for world in worlds:
		if world.debug_only and not OS.is_debug_build():
			continue
		result.append(world)
	return result


func visible_levels() -> Array[LevelData]:
	var result: Array[LevelData] = []
	var seen_paths: Dictionary = {}

	# Keep every original flat-catalog entry (including non-playable placeholders).
	for level in levels:
		if level == null or (level.debug_only and not OS.is_debug_build()):
			continue
		_append_unique(result, seen_paths, level)

	# Also expose levels added through the new world catalog.
	for world in visible_worlds():
		for level in world.visible_levels():
			_append_unique(result, seen_paths, level)
	return result


func _append_unique(result: Array[LevelData], seen_paths: Dictionary, level: LevelData) -> void:
	var key := level.scene_path if not level.scene_path.is_empty() else "__placeholder__" + level.display_name
	if seen_paths.has(key):
		return
	seen_paths[key] = true
	result.append(level)


func find_level(scene_path: String) -> LevelData:
	for level in visible_levels():
		if level.scene_path == scene_path:
			return level
	return null


## The playable level that follows this one inside its world, or "" if it is the last.
func next_level_path(scene_path: String) -> String:
	for world in visible_worlds():
		var world_levels := world.visible_levels()
		for index in world_levels.size():
			if world_levels[index].scene_path != scene_path:
				continue
			if index + 1 < world_levels.size():
				return world_levels[index + 1].scene_path
			return ""
	return ""
