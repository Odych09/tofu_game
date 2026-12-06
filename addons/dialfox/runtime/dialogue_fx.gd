@tool
class_name DialogueFX
extends RefCounted

static var reveal_times: Dictionary = {}


static func install(label: RichTextLabel) -> void:
	if not is_instance_valid(label):
		return

	for fx: RichTextEffect in [
		Bounce.new(),
		Shiver.new(),
		Jelly.new(),
		Swing.new(),
		Glitch.new(),
		Flicker.new(),
		Pop.new()
	]:
		label.install_effect(fx)


static func _hash01(a: float, b: float) -> float:
	return fposmod(
		sin(a * 12.9898 + b * 78.233) * 43758.5453,
		1.0
	)


class Bounce extends RichTextEffect:
	var bbcode := "bounce"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var freq: float = c.env.get("freq", 9.0)
		var amp: float = c.env.get("amp", 3.0)

		c.transform.origin.y -= absf(
			sin(c.elapsed_time * freq + c.relative_index * 0.6)
		) * amp

		return true


class Shiver extends RichTextEffect:
	var bbcode := "shiver"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var amp: float = c.env.get("amp", 1.5)
		var t := floorf(c.elapsed_time * 30.0)

		c.transform.origin.x += (
			DialogueFX._hash01(c.relative_index, t) - 0.5
		) * 2.0 * amp

		c.transform.origin.y += (
			DialogueFX._hash01(c.relative_index + 7.0, t) - 0.5
		) * 2.0 * amp

		return true


class Jelly extends RichTextEffect:
	var bbcode := "jelly"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var freq: float = c.env.get("freq", 7.0)
		var amp: float = c.env.get("amp", 0.18)

		var s := sin(
			c.elapsed_time * freq + c.relative_index * 0.5
		) * amp

		var sx := maxf(1.0 - s * 0.6, 0.05)
		var sy := maxf(1.0 + s, 0.05)

		c.transform = c.transform.scaled_local(Vector2(sx, sy))

		return true


class Swing extends RichTextEffect:
	var bbcode := "swing"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var freq: float = c.env.get("freq", 4.0)
		var angle: float = c.env.get("angle", 0.2)

		c.transform = c.transform.rotated_local(
			sin(c.elapsed_time * freq + c.relative_index * 0.4) * angle
		)

		return true


class Glitch extends RichTextEffect:
	var bbcode := "glitch"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var t := floorf(c.elapsed_time * 12.0)
		var r := DialogueFX._hash01(c.relative_index, t)

		if r > 0.82:
			c.transform.origin.x += (r - 0.9) * 40.0
			c.color = (
				Color(1.0, 0.25, 0.5)
				if r > 0.91
				else Color(0.2, 0.9, 1.0)
			)

		return true


class Flicker extends RichTextEffect:
	var bbcode := "flicker"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var t := floorf(c.elapsed_time * 10.0 + c.relative_index)

		c.color.a = (
			0.35
			if DialogueFX._hash01(c.relative_index, t) > 0.6
			else 1.0
		)

		return true


class Pop extends RichTextEffect:
	var bbcode := "pop"

	func _process_custom_fx(c: CharFXTransform) -> bool:
		var born: float = DialogueFX.reveal_times.get(c.range.x, -1.0)

		if born < 0.0:
			return true

		var age: float = Time.get_ticks_msec() / 1000.0 - born

		const DURATION := 0.22

		if age >= DURATION:
			return true

		var t := clampf(age / DURATION, 0.0, 1.0)

		var s := (
			1.0
			+ 2.70158 * pow(t - 1.0, 3.0)
			+ 1.70158 * pow(t - 1.0, 2.0)
		)

		s = maxf(s, 0.05)

		c.transform = c.transform.scaled_local(
			Vector2(s, s)
		)

		c.transform.origin.y += (1.0 - t) * 6.0

		return true
