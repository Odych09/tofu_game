class_name SettingSlider
extends HBoxContainer

signal value_changed(value: float)

@export var title := "VOLUME"

@onready var name_label: Label = %NameLabel
@onready var slider: HSlider = %Slider
@onready var value_label: Label = %ValueLabel


func _ready() -> void:
	name_label.text = title
	slider.value_changed.connect(on_slider_changed)
	slider.focus_entered.connect(UiSounds.play_focus)
	slider.mouse_entered.connect(slider.grab_focus)
	update_label(slider.value)


func set_value_silent(value: float) -> void:
	slider.set_value_no_signal(value)
	update_label(value)


func on_slider_changed(value: float) -> void:
	update_label(value)
	UiSounds.play_tick()
	value_changed.emit(value)


func update_label(value: float) -> void:
	value_label.text = "%d%%" % roundi(value * 100.0)
