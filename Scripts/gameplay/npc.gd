class_name Npc
extends Node2D

signal talked

@export_file("*.dlg") var dialogue_path := ""
@export var start_label := ""
@export var prompt_text := "TALK"

@onready var interact_zone: InteractZone = $InteractZone


func _ready() -> void:
	interact_zone.prompt_text = prompt_text
	interact_zone.interacted.connect(talk)


func talk(_player: Node2D) -> void:
	if dialogue_path == "":
		return
	talked.emit()
	await DialogueRunner.run(self, dialogue_path, start_label)
	interact_zone.refresh_prompt()
