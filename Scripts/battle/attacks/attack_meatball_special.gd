extends RavioliAttack
## Meatballs lobbed in from above. A flashing strip shows where each one lands, then it bounces twice.

# [beat, offsets from where McDaniel stands]
const VOLLEYS := [
	[0.0, [0]],
	[2.0, [-160, 160]],
	[4.0, [0]],
	[6.0, [-220, 0, 220]],
	[8.0, [-100, 100]],
	[10.0, [-240, -80, 80, 240]],
	[12.0, [-140, 0, 140]],
]


func run() -> void:
	for volley in VOLLEYS:
		await at_beat(volley[0])
		if battle.aborted:
			return
		battle.ravioli.play_reaction(&"throw")
		var aim := soul_position().x
		for offset in volley[1]:
			lob_meatball(aim + offset, 1.0)
	await at_beat(16.0)
