extends RavioliAttack
## Pigeons cross the box along a lane that flashes first. Each one drops a present when it passes McDaniel.

const PIGEON_SPEED := 560.0
const LANE_WARNING_BEATS := 1.5
const LANE_FRACTIONS := [0.14, 0.38, 0.62, 0.86]

# [beat the lane starts flashing, lane, comes from the left]
const FLIGHTS := [
	[0.0, 1, true], [1.0, 3, false], [2.0, 0, true], [3.0, 2, false],
	[4.0, 1, false], [5.0, 3, true], [6.0, 0, false], [7.0, 2, true],
	[8.0, 0, true], [8.0, 2, false], [10.0, 1, true], [10.0, 3, false],
	[12.0, 0, false], [12.0, 2, true],
]


func _ready() -> void:
	box_size = Vector2(620, 420)


func run() -> void:
	for flight in FLIGHTS:
		await at_beat(flight[0])
		if battle.aborted:
			return
		_start_flight(flight[1], flight[2])
	await at_beat(16.0)


func _start_flight(lane: int, from_left: bool) -> void:
	var inner := arena()
	var lane_y: float = inner.position.y + inner.size.y * LANE_FRACTIONS[lane]
	make_warning_strip(Vector2(inner.get_center().x, lane_y), Vector2(inner.size.x, 54), LANE_WARNING_BEATS)
	battle.sfx.play(&"warning")
	await get_tree().create_timer(LANE_WARNING_BEATS * BEAT).timeout
	if battle.aborted:
		return
	var edge := inner.position.x - 70.0 if from_left else inner.end.x + 70.0
	var direction := 1.0 if from_left else -1.0
	var pigeon := make_bullet(TEX_PIGEON, 4)
	pigeon.set_box_hitbox(Vector2(50, 30))
	pigeon.sprite.flip_h = not from_left
	pigeon.despawn_rect = inner.grow(200)
	pigeon.launch(Vector2(edge, lane_y), Vector2(direction * PIGEON_SPEED, 0))
	battle.sfx.play(&"whoosh", 1.4)
	var delay := absf(soul_position().x - edge) / PIGEON_SPEED
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(pigeon) and not battle.aborted:
		_drop_present(pigeon.global_position)


func _drop_present(from: Vector2) -> void:
	var present := make_bullet(TEX_PIGEON_DROP, 3)
	present.set_circle_hitbox(9.0)
	present.acceleration = Vector2(0, 900)
	present.despawn_rect = arena()
	present.launch(from, Vector2.ZERO)
