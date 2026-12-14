extends RavioliAttack
## The one attack where McDaniel turns back into a platformer hero. Jump over the cans on the beat.

const CAN_SPEED := 420.0
const LID_SPEED := 330.0

# [beat the thing reaches the middle, kind, comes from the left]
const WAVE := [
	[2.0, &"can", false], [4.0, &"can", false], [6.0, &"can", false],
	[8.0, &"stack", false], [10.0, &"can", true], [12.0, &"stack", true],
	[12.0, &"lid", false], [14.0, &"can", false], [14.0, &"lid", true],
	[15.0, &"can", true],
]


func _ready() -> void:
	box_size = Vector2(820, 300)
	soul_mode = Soul.Mode.GRAVITY


func run() -> void:
	var inner := arena()
	for item in WAVE:
		var speed := LID_SPEED if item[1] == &"lid" else CAN_SPEED
		var travel_time := (inner.size.x * 0.5 + 60.0) / speed
		_spawn_later(item, speed, item[0] - travel_time / BEAT)
	# Let the final can/lid travel completely through the arena before cleanup.
	await at_beat(18.0)


func _spawn_later(item: Array, speed: float, beat: float) -> void:
	await at_beat(maxf(beat, 0.0))
	if battle.aborted:
		return
	var inner := arena()
	var from_left: bool = item[2]
	var edge := inner.position.x - 60.0 if from_left else inner.end.x + 60.0
	var direction := 1.0 if from_left else -1.0
	match item[1]:
		&"can":
			_spawn_can(edge, inner.end.y - 28.0, direction * speed)
		&"stack":
			_spawn_can(edge, inner.end.y - 28.0, direction * speed)
			_spawn_can(edge, inner.end.y - 84.0, direction * speed)
		&"lid":
			_spawn_lid(edge, inner.end.y - 120.0, direction * speed)
	battle.sfx.play(&"whoosh", 0.8)


func _spawn_can(x: float, y: float, velocity_x: float) -> void:
	var can := make_bullet(TEX_CAN, 4)
	can.set_box_hitbox(Vector2(32, 50))
	can.despawn_rect = arena().grow(160)
	can.launch(Vector2(x, y), Vector2(velocity_x, 0))


func _spawn_lid(x: float, y: float, velocity_x: float) -> void:
	var lid := make_bullet(TEX_LID, 4)
	lid.set_circle_hitbox(20.0)
	lid.spin = 9.0
	lid.despawn_rect = arena().grow(160)
	lid.launch(Vector2(x, y), Vector2(velocity_x, 0))
