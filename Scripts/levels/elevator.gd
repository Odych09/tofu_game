extends Node2D

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var anouncement: AudioStreamPlayer2D = $anouncement
@onready var player: CharacterBody2D = $Player
@onready var speaker: Sprite2D = $Speaker
@onready var level_manager: LevelManager = $LevelManager


func _ready() -> void:
	await get_tree().create_timer(7).timeout
	
	anouncement.play()
	animation_player.play("talking_speaker")
	await anouncement.finished
	animation_player.stop()
	
	await DialogueRunner.run(speaker,"res://resources/dialogues/elevator/elevator.dlg","")
	await get_tree().create_timer(4).timeout 
	level_manager.complete_level()
	
	
