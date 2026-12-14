class_name WorldCard
extends Button

@onready var thumb_color: ColorRect = %ThumbColor
@onready var thumb_image: TextureRect = %ThumbImage
@onready var number_label: Label = %NumberLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var name_label: Label = %NameLabel
@onready var status_label: Label = %StatusLabel

var world: WorldData


func setup(data: WorldData, number: int) -> void:
	world = data
	size = custom_minimum_size
	pivot_offset = size / 2.0
	subtitle_label.text = data.subtitle
	name_label.text = data.display_name
	thumb_color.color = data.tint
	thumb_image.texture = data.thumbnail
	thumb_image.visible = data.thumbnail != null
	number_label.text = "0%d" % number
	if data.is_playable():
		status_label.text = "%d / %d CLEARED" % [data.cleared_count(), data.playable_levels().size()]
	else:
		status_label.text = "COMING SOON"
		thumb_color.color = data.tint.darkened(0.55)
		thumb_image.modulate = Color(0.35, 0.35, 0.35)


func set_selected(is_selected: bool) -> void:
	set_pressed_no_signal(is_selected)


func shake() -> void:
	var tween := create_tween()
	tween.tween_property(self, "rotation", deg_to_rad(3.0), 0.05)
	tween.tween_property(self, "rotation", deg_to_rad(-3.0), 0.08)
	tween.tween_property(self, "rotation", 0.0, 0.05)
