extends Area2D
class_name MenuSign

signal punched

var wobble_tween: Tween


func take_punch(power: float, _direction: Vector2, _puncher) -> bool:
	punched.emit()

	if wobble_tween:
		wobble_tween.kill()
	rotation = deg_to_rad(12.0) * minf(power, 1.5)
	wobble_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	wobble_tween.tween_property(self, "rotation", 0.0, 0.6)
	return true
