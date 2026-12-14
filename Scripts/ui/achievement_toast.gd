extends PanelContainer

signal finished

const HIDDEN_Y := -170.0
const SHOWN_Y := 40.0
const LEFT_X := 60.0

@onready var title_label: Label = %TitleLabel
@onready var header_label: Label = %HeaderLabel


func play(title: String, header := "ACHIEVEMENT UNLOCKED") -> void:
	title_label.text = title
	header_label.text = header
	position = Vector2(LEFT_X, HIDDEN_Y)
	var tween := create_tween()
	tween.tween_property(self, "position:y", SHOWN_Y, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.6)
	tween.tween_property(self, "position:y", HIDDEN_Y, 0.3)
	tween.tween_callback(finished.emit)
	tween.tween_callback(queue_free)
