class_name AttackBar
extends Node2D
## The FIGHT timing bar. A cursor slides across, you press confirm, the closer to the middle the harder you hit.

const WIDTH := 960.0
const HEIGHT := 150.0
const CURSOR_SPEED := 820.0
const GRACE_TIME := 0.2

var _cursor_x := 0.0
var _result_flash := 0.0


func _ready() -> void:
	visible = false


## Returns how well the hit landed: 0.0 is a miss, 1.0 is dead centre.
func run() -> float:
	visible = true
	_cursor_x = -WIDTH * 0.5
	var elapsed := 0.0
	var accuracy := 0.0
	while _cursor_x < WIDTH * 0.5:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		_cursor_x += CURSOR_SPEED * delta
		queue_redraw()
		if elapsed > GRACE_TIME and Input.is_action_just_pressed(&"battle_confirm"):
			accuracy = 1.0 - absf(_cursor_x) / (WIDTH * 0.5)
			break
	await _flash_cursor()
	visible = false
	return accuracy


func _flash_cursor() -> void:
	for blink in 4:
		_result_flash = 1.0 if blink % 2 == 0 else 0.0
		queue_redraw()
		await get_tree().create_timer(0.07).timeout


func _draw() -> void:
	var area := Rect2(-WIDTH * 0.5, -HEIGHT * 0.5, WIDTH, HEIGHT)
	draw_rect(area, Color(0.08, 0.08, 0.08))
	draw_rect(area, Color.WHITE, false, 6.0)
	for band in 5:
		var half_width := WIDTH * 0.5 * (1.0 - band * 0.2)
		var shade := Color(0.2 + band * 0.12, 0.7, 0.2) if band > 0 else Color(0.25, 0.25, 0.25)
		draw_rect(Rect2(-half_width, -HEIGHT * 0.5 + 8.0, half_width * 2.0, HEIGHT - 16.0), Color(shade, 0.35))
	draw_line(Vector2(0, -HEIGHT * 0.5), Vector2(0, HEIGHT * 0.5), Color(1, 1, 0, 0.8), 4.0)
	var cursor_color := Color.WHITE if _result_flash < 0.5 else Color(1, 0.3, 0.3)
	draw_rect(Rect2(_cursor_x - 7.0, -HEIGHT * 0.5 - 6.0, 14.0, HEIGHT + 12.0), cursor_color)
