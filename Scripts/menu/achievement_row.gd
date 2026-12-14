class_name AchievementRow
extends Button

@onready var star_icon: TextureRect = %Icon
@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var status_label: Label = %StatusLabel

const LOCKED_TINT := Color(0.35, 0.3, 0.32)
const UNLOCKED_TINT := Color(1.0, 0.84, 0.12)


func _ready() -> void:
	mouse_entered.connect(grab_focus)
	focus_entered.connect(UiSounds.play_focus)


func setup(data: AchievementData, is_unlocked: bool) -> void:
	title_label.text = data.title
	description_label.text = data.description
	status_label.text = "DONE" if is_unlocked else "LOCKED"
	star_icon.modulate = UNLOCKED_TINT if is_unlocked else LOCKED_TINT
	title_label.modulate = Color.WHITE if is_unlocked else Color(0.75, 0.7, 0.7)
