class_name InteractZone
extends Area2D

signal interacted(player: Node2D)

@export var prompt_text := "TALK"
@export var interact_action := &"interact"

@onready var prompt: InteractPrompt = $Prompt

var player_inside: Node2D


func _ready() -> void:
	prompt.set_label(prompt_text)
	body_entered.connect(on_body_entered)
	body_exited.connect(on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if player_inside == null or DialFox.is_active:
		return
	if event.is_action_pressed(interact_action):
		get_viewport().set_input_as_handled()
		prompt.hide_prompt()
		interacted.emit(player_inside)


func on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_inside = body
		prompt.show_prompt()


func on_body_exited(body: Node2D) -> void:
	if body == player_inside:
		player_inside = null
		prompt.hide_prompt()


func refresh_prompt() -> void:
	if player_inside != null:
		prompt.show_prompt()
