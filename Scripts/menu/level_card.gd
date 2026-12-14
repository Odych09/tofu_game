class_name LevelCard
extends Button

signal chosen(level: LevelData)

const FOCUS_SCALE := 1.07

@onready var thumb_color: ColorRect = %ThumbColor
@onready var thumb_image: TextureRect = %ThumbImage
@onready var number_label: Label = %NumberLabel
@onready var name_label: Label = %NameLabel
@onready var best_label: Label = %BestLabel

var level: LevelData


func _ready() -> void:
	pivot_offset = custom_minimum_size / 2.0
	mouse_entered.connect(grab_focus)
	focus_entered.connect(on_focus_changed.bind(true))
	focus_exited.connect(on_focus_changed.bind(false))
	pressed.connect(on_pressed)


func setup(data: LevelData, number: int) -> void:
	level = data
	name_label.text = data.display_name
	thumb_color.color = data.tint
	thumb_image.texture = data.thumbnail
	thumb_image.visible = data.thumbnail != null
	number_label.visible = data.thumbnail == null
	if not data.is_playable():
		disabled = true
		number_label.text = "?"
		best_label.text = ""
		return
	number_label.text = "0%d" % number
	var best := SaveData.get_best(data.scene_path)
	best_label.text = "NOT PLAYED" if best.time < 0.0 else "%s   RANK %s" % [format_time(best.time), best.rank]


func on_focus_changed(has_focus: bool) -> void:
	if has_focus:
		UiSounds.play_focus()
	var target := Vector2.ONE * (FOCUS_SCALE if has_focus else 1.0)
	create_tween().tween_property(self, "scale", target, 0.12)


func on_pressed() -> void:
	UiSounds.play_confirm()
	chosen.emit(level)


func format_time(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds / 60.0), fmod(seconds, 60.0)]
