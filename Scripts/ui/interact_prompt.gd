class_name InteractPrompt
extends Node2D

const BOB_HEIGHT := 8.0

@export var interact_action := &"interact"

@onready var key_label: Label = %KeyLabel
@onready var text_label: Label = %TextLabel

var rest_y := 0.0
var fade_tween: Tween


func _ready() -> void:
	rest_y = position.y
	modulate.a = 0.0
	visible = false
	key_label.text = get_key_text()
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(self, "position:y", rest_y - BOB_HEIGHT, 0.6)
	bob.tween_property(self, "position:y", rest_y, 0.6)


func set_label(text: String) -> void:
	text_label.text = text


func show_prompt() -> void:
	key_label.text = get_key_text()
	visible = true
	fade_to(1.0)


func hide_prompt() -> void:
	fade_to(0.0)


func fade_to(alpha: float) -> void:
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(self, "modulate:a", alpha, 0.15)
	if alpha == 0.0:
		fade_tween.tween_callback(hide)


func get_key_text() -> String:
	if not Input.get_connected_joypads().is_empty():
		return "Y"
	for event in InputMap.action_get_events(interact_action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
	return "E"
