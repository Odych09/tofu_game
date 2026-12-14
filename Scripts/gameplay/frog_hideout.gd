extends Node

const SHOWCASE_PATH := "res://resources/dialogues/mafia_frog/frog_showcase.dlg"


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or DialFox.is_active:
		return
	var key_event := event as InputEventKey
	if key_event and key_event.pressed and not key_event.echo \
			and key_event.keycode in [KEY_F1, KEY_F3]:
		DialogueRunner.run(self, SHOWCASE_PATH)
