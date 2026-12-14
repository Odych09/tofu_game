class_name CheatRow
extends Button

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var status_label: Label = %StatusLabel

var cheat: CheatData


func _ready() -> void:
	mouse_entered.connect(grab_focus)
	focus_entered.connect(UiSounds.play_focus)


func setup(data: CheatData) -> void:
	cheat = data
	var is_unlocked := Cheats.is_unlocked(data.id)
	if not is_unlocked:
		title_label.text = "?  ".repeat(data.code.length()).strip_edges()
		description_label.text = "%s  (%d letters)" % [data.hint, data.code.length()]
		status_label.text = "LOCKED"
		title_label.modulate = Color(0.7, 0.65, 0.7)
		return
	title_label.text = data.title
	description_label.text = data.description
	title_label.modulate = Color.WHITE
	if data.kind == CheatData.Kind.ONE_SHOT:
		status_label.text = "USED"
	else:
		status_label.text = "ON" if Cheats.is_active(data.id) else "OFF"
