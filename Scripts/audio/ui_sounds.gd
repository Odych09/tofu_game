extends Node

@export var focus_pitch_variation := 0.05

@onready var focus_sound: AudioStreamPlayer = $Focus
@onready var confirm_sound: AudioStreamPlayer = $Confirm
@onready var back_sound: AudioStreamPlayer = $Back
@onready var tick_sound: AudioStreamPlayer = $Tick
@onready var error_sound: AudioStreamPlayer = $Error
@onready var success_sound: AudioStreamPlayer = $Success

var base_pitches := {}


func _ready() -> void:
	for slot in get_children():
		base_pitches[slot] = slot.pitch_scale


func play_focus() -> void:
	play_slot(focus_sound, true)


func play_confirm() -> void:
	play_slot(confirm_sound)


func play_back() -> void:
	play_slot(back_sound)


func play_tick() -> void:
	play_slot(tick_sound, true)


func play_error() -> void:
	play_slot(error_sound)


func play_success() -> void:
	play_slot(success_sound)


func play_slot(slot: AudioStreamPlayer, vary_pitch := false) -> void:
	if slot.stream == null:
		return
	var base_pitch: float = base_pitches[slot]
	slot.pitch_scale = base_pitch * (1.0 + randf_range(-focus_pitch_variation, focus_pitch_variation)) if vary_pitch else base_pitch
	slot.play()
