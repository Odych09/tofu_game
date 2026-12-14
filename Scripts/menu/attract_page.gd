extends TvPage

@onready var title: Label = %Title
@onready var prompt: Label = %Prompt
@onready var tofu: TextureRect = %Tofu


func _ready() -> void:
	title.pivot_offset = title.size / 2.0
	var wobble := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	wobble.tween_property(title, "rotation", deg_to_rad(2.0), 1.1)
	wobble.parallel().tween_property(title, "scale", Vector2(1.04, 1.04), 1.1)
	wobble.tween_property(title, "rotation", deg_to_rad(-2.0), 1.1)
	wobble.parallel().tween_property(title, "scale", Vector2.ONE, 1.1)

	var blink := create_tween().set_loops()
	blink.tween_property(prompt, "modulate:a", 0.25, 0.5)
	blink.tween_property(prompt, "modulate:a", 1.0, 0.5)

	var rest_y := tofu.position.y
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(tofu, "position:y", rest_y - 16.0, 0.7)
	bob.tween_property(tofu, "position:y", rest_y, 0.7)
