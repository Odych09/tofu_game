extends RavioliAttack
## The finale. Four phrases of two bars each, built from the earlier attacks, ending with a lid slam on the last beat of the song.

const PHRASE_BEATS := 8.0
const PHRASE_COUNT := 4
const SLAM_GAP := 170.0

var _lid_count := 0


func _ready() -> void:
	box_size = Vector2(580, 380)


func run() -> void:
	var late_beats := (battle.music.time - start_time) / BEAT
	var first_phrase := clampi(int(late_beats / PHRASE_BEATS), 0, PHRASE_COUNT - 1)
	for phrase in range(first_phrase, PHRASE_COUNT):
		if battle.aborted:
			return
		await at_beat(phrase * PHRASE_BEATS)
		match phrase:
			0:
				await _carts(phrase * PHRASE_BEATS)
			1:
				await _meatball_rain(phrase * PHRASE_BEATS)
			2:
				await _noodle_crossfire(phrase * PHRASE_BEATS)
			3:
				await _lids_and_slam(phrase * PHRASE_BEATS)


func _lane(fraction: float) -> float:
	var inner := arena()
	return inner.position.y + inner.size.y * fraction


func _carts(base: float) -> void:
	launch_cart(_lane(0.75), true)
	await at_beat(base + 2.0)
	launch_cart(_lane(0.22), false)
	await at_beat(base + 4.0)
	launch_cart(_lane(0.5), true, 1.0, 640.0)
	await at_beat(base + 6.0)
	launch_cart(_lane(0.78), false, 1.0, 640.0)
	launch_cart(_lane(0.2), true, 1.0, 640.0)
	await at_beat(base + 8.0)


func _meatball_rain(base: float) -> void:
	for beat in 8:
		await at_beat(base + beat)
		if battle.aborted:
			return
		battle.ravioli.play_reaction(&"throw")
		var side := -1.0 if beat % 2 == 0 else 1.0
		lob_meatball(soul_position().x + side * 90.0, 0.8)
		if beat % 4 == 3:
			lob_meatball(soul_position().x - side * 200.0, 0.8)
	await at_beat(base + 8.0)


func _noodle_crossfire(base: float) -> void:
	var inner := arena()
	await at_beat(base)
	slap_horizontal(soul_position().y, 1.5)
	await at_beat(base + 1.5)
	slap_vertical(soul_position().x, 1.5)
	await at_beat(base + 3.0)
	slap_diagonal(true, 1.5)
	slap_diagonal(false, 1.5)
	await at_beat(base + 5.0)
	slap_horizontal(inner.position.y + inner.size.y * 0.2, 1.5)
	slap_horizontal(inner.position.y + inner.size.y * 0.8, 1.5)
	await at_beat(base + 6.5)
	slap_vertical(soul_position().x, 1.5)
	slap_horizontal(soul_position().y, 1.5)
	await at_beat(base + 8.0)


func _lids_and_slam(base: float) -> void:
	var inner := arena()
	for lid_index in 2:
		var lid := make_bullet(TEX_LID, 4)
		lid.set_circle_hitbox(20.0)
		lid.spin = 8.0
		lid.wall_rect = inner.grow(-20)
		lid.despawn_rect = Rect2()
		var direction := Vector2(1, 0.7) if lid_index == 0 else Vector2(-1, 0.55)
		lid.launch(inner.get_center() + Vector2(lid_index * 120.0 - 60.0, -80.0), direction.normalized() * 400.0)
	await at_beat(base + 1.0)
	launch_cart(_lane(0.5), false, 1.0, 680.0)
	await at_beat(base + 5.5)
	_lid_slam(2.0)
	await at_beat(base + 8.0)


## Two walls of lid close in, leaving a gap where McDaniel stood when the warning started.
func _lid_slam(warn_beats: float) -> void:
	var inner := arena()
	var gap_center := clampf(soul_position().x, inner.position.x + SLAM_GAP, inner.end.x - SLAM_GAP)
	var left_width := gap_center - SLAM_GAP * 0.5 - inner.position.x
	var right_width := inner.end.x - (gap_center + SLAM_GAP * 0.5)
	for part in [[inner.position.x + left_width * 0.5, left_width], [inner.end.x - right_width * 0.5, right_width]]:
		var wall := make_hazard(Vector2(part[0], inner.get_center().y), Vector2(part[1], inner.size.y), warn_beats)
		wall.damage = 6
		wall.active_time = 0.35
	battle.sfx.play(&"warning")
	get_tree().create_timer(warn_beats * BEAT).timeout.connect(battle.slam_effect)
