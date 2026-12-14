class_name TvButton
extends Button


func _ready() -> void:
	mouse_entered.connect(grab_focus)
	focus_entered.connect(UiSounds.play_focus)
	pressed.connect(UiSounds.play_confirm)
