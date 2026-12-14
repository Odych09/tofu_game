extends RavioliAttack
## Ravioli cracks a noodle like a whip. A red strip shows the line, then it slaps and goes limp.

const AIM := -1.0 # use McDaniel's current position

# [beat, kind, where (0..1 across the box, or AIM), warning beats]
const SLAPS := [
	[0.0, &"h", AIM, 2.0],
	[2.0, &"v", AIM, 2.0],
	[4.0, &"h", 0.15, 2.0], [4.0, &"h", 0.85, 2.0],
	[6.0, &"v", 0.15, 2.0], [6.0, &"v", 0.85, 2.0],
	[8.0, &"h", AIM, 2.0], [8.0, &"v", AIM, 2.0],
	[10.0, &"d", 1.0, 2.0], [10.0, &"d", 0.0, 2.0],
	[12.0, &"h", 0.3, 1.5], [12.0, &"h", 0.7, 1.5],
	[13.0, &"v", 0.5, 1.5],
	[14.0, &"h", AIM, 1.5], [14.5, &"v", AIM, 1.5],
]


func _ready() -> void:
	box_size = Vector2(640, 360)


func run() -> void:
	for step in SLAPS:
		await at_beat(step[0])
		if battle.aborted:
			return
		_spawn(step)
	await at_beat(18.0)


func _spawn(step: Array) -> void:
	var inner := arena()
	var spot: float = step[2]
	battle.ravioli.play_reaction(&"throw")
	battle.sfx.play(&"warning")
	match step[1]:
		&"h":
			var y := soul_position().y if spot == AIM else inner.position.y + inner.size.y * spot
			slap_horizontal(y, step[3])
		&"v":
			var x := soul_position().x if spot == AIM else inner.position.x + inner.size.x * spot
			slap_vertical(x, step[3])
		&"d":
			slap_diagonal(spot > 0.5, step[3])
