extends CanvasLayer
class_name BossUi

const BAR_WIDTH := 900.0

@onready var fill: ColorRect = $Root/Bar/Fill
@onready var banner: Label = $Root/Banner
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var fill_tween: Tween


func set_health(current: int, maximum: int) -> void:
	if fill_tween:
		fill_tween.kill()
	fill_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fill_tween.tween_property(fill, "size:x", BAR_WIDTH * float(current) / float(maximum), 0.3)


func show_banner(text: String) -> void:
	banner.text = text
	animation_player.play(&"banner")
