class_name SettingToggle
extends HBoxContainer

signal toggled(is_on: bool)

@export var title := "OPTION"

@onready var name_label: Label = %NameLabel
@onready var toggle_button: Button = %ToggleButton


func _ready() -> void:
	name_label.text = title
	toggle_button.toggled.connect(on_button_toggled)
	update_text(toggle_button.button_pressed)


func set_on_silent(is_on: bool) -> void:
	toggle_button.set_pressed_no_signal(is_on)
	update_text(is_on)


func on_button_toggled(is_on: bool) -> void:
	update_text(is_on)
	toggled.emit(is_on)


func update_text(is_on: bool) -> void:
	toggle_button.text = "ON" if is_on else "OFF"
