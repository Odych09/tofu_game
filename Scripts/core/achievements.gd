extends Node

signal unlocked(id: StringName)

const TOAST_SCENE := preload("res://Scenes/ui/achievement_toast.tscn")

@onready var toast_layer: CanvasLayer = $ToastLayer

var toast_queue: Array[Dictionary] = []
var toast_active := false


func all_achievements() -> Array[AchievementData]:
	return Game.ACHIEVEMENTS.achievements


func total_count() -> int:
	return all_achievements().size()


func is_unlocked(id: StringName) -> bool:
	return SaveData.config.get_value("achievements", id, false)


func unlocked_count() -> int:
	var count := 0
	for data in all_achievements():
		if is_unlocked(data.id):
			count += 1
	return count


func unlock(id: StringName) -> void:
	if is_unlocked(id):
		return
	for data in all_achievements():
		if data.id == id:
			SaveData.config.set_value("achievements", id, true)
			SaveData.save()
			unlocked.emit(id)
			toast_queue.append({"header": "ACHIEVEMENT UNLOCKED", "title": data.title})
	if not toast_active:
		show_next_toast()


func show_banner(header: String, title: String) -> void:
	toast_queue.append({"header": header, "title": title})
	if not toast_active:
		show_next_toast()


func on_level_completed(path: String, results: Dictionary) -> void:
	for data in all_achievements():
		if level_condition_met(data, path, results):
			unlock(data.id)


func level_condition_met(data: AchievementData, path: String, results: Dictionary) -> bool:
	match data.kind:
		AchievementData.Kind.FINISH_ANY_LEVEL:
			return true
		AchievementData.Kind.FINISH_LEVEL:
			return path == data.level_scene_path
		AchievementData.Kind.COLLECT_ALL_SCRAP:
			return results.total_collectibles > 0 and results.collected >= results.total_collectibles
		AchievementData.Kind.FINISH_UNDER_PAR_TIME:
			return results.time <= results.par_time
		AchievementData.Kind.FINISH_WITHOUT_DYING:
			return results.deaths == 0
	return false


func on_kills(total: int) -> void:
	for data in all_achievements():
		if data.kind == AchievementData.Kind.TOTAL_KILLS and total >= data.goal:
			unlock(data.id)


func show_next_toast() -> void:
	if toast_queue.is_empty():
		toast_active = false
		return
	toast_active = true
	var toast := TOAST_SCENE.instantiate()
	toast_layer.add_child(toast)
	toast.finished.connect(show_next_toast)
	var entry: Dictionary = toast_queue.pop_front()
	toast.play(entry.title, entry.header)
