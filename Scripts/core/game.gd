class_name Game
extends RefCounted

const MAIN_MENU_PATH := "res://Scenes/menu/main_menu_3d.tscn"
const LEVELS: LevelCatalog = preload("res://resources/level_catalog.tres")
const ACHIEVEMENTS: AchievementCatalog = preload("res://resources/achievement_catalog.tres")
const CHEATS: CheatCatalog = preload("res://resources/cheat_catalog.tres")

static var selected_world: WorldData
