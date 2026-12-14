class_name BattleTimeline
extends RefCounted
## Everything that depends on the music lives here. If you swap the track, this is the only file to edit.
## The current track ("bossfight theme.ogg") is 88 s long at 120 BPM, so one bar is 2 seconds.

const BPM := 120.0
const BEAT := 60.0 / BPM
const BAR := BEAT * 4.0

# Where each section of the track starts, in seconds.
const SECTIONS: Array[Dictionary] = [
	{"name": &"intro", "start": 0.0},
	{"name": &"groove", "start": 16.0},
	{"name": &"drive", "start": 32.0},
	{"name": &"breakdown", "start": 56.0},
	{"name": &"climax", "start": 68.0},
	{"name": &"outro", "start": 84.0},
]

# Which attacks can be picked while a section is playing. The names match the nodes under Attacks.
const ATTACKS_PER_SECTION := {
	&"intro": [&"MeatballSpecial"],
	&"groove": [&"MeatballSpecial", &"PigeonSquad"],
	&"drive": [&"MousetrapBuffet", &"SpaghettiSlap"],
	&"breakdown": [&"RollingCans"],
}

const FINALE_START := 68.0 # the drop: the Rat Race starts here
const FINALE_BUILDUP := 62.0 # after this the menu is closed and Ravioli takes over
const FINALE_END := 84.0 # the last hit of the track
const MUSIC_END := 88.0

const MENU_FORCE_FINALE_AT := 66.0 # if the player is still in the menu, Ravioli takes it away


static func section_at(time: float) -> StringName:
	var current: StringName = SECTIONS[0]["name"]
	for section in SECTIONS:
		if time >= section["start"]:
			current = section["name"]
	return current


static func next_bar_after(time: float, minimum_gap := 0.0) -> float:
	return ceilf((time + minimum_gap) / BAR) * BAR
