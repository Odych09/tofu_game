class_name AchievementData
extends Resource

enum Kind {
	MANUAL,
	FINISH_ANY_LEVEL,
	FINISH_LEVEL,
	COLLECT_ALL_SCRAP,
	FINISH_UNDER_PAR_TIME,
	FINISH_WITHOUT_DYING,
	TOTAL_KILLS,
}

@export var id := &"new_achievement"
@export var title := "NEW ACHIEVEMENT"
@export var description := ""
@export var kind := Kind.MANUAL
@export_file("*.tscn") var level_scene_path := ""
@export var goal := 1
