class_name Afterimage
extends Sprite2D

@export var fade_time := 0.3

var fade_tween: Tween


## Copies the current frame of the source sprite and fades out. The player reuses
## its afterimages, so this hides itself at the end instead of freeing.
func setup(source: AnimatedSprite2D, tint: Color) -> void:
	texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	centered = source.centered
	offset = source.offset
	flip_h = source.flip_h
	modulate = tint
	global_transform = source.global_transform
	reset_physics_interpolation()
	show()

	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(self, "modulate:a", 0.0, fade_time)
	fade_tween.tween_callback(hide)
