extends Area2D
class_name LevelGoal

@export var needs_all_scrap := false

@onready var label: Label = $Label

var is_finished := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if is_finished or not LevelUtils.is_player(body):
		return

	var manager := LevelUtils.get_manager(get_tree())
	if manager == null:
		return
	if needs_all_scrap and manager.collected < manager.total_collectibles:
		label.text = "COLLECT ALL SCRAP"
		return

	is_finished = true
	manager.complete_level()
