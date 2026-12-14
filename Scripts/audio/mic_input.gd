extends Node

const BUS_NAME := "MicCapture"
const LOUD_DB_MIN_SENSITIVITY := -12.0
const LOUD_DB_MAX_SENSITIVITY := -30.0
const DYNAMIC_RANGE_DB := 30.0

var is_available := false
var level := 0.0
var raw_db := -80.0
var capture: AudioEffectCapture

@onready var mic_player: AudioStreamPlayer = $MicPlayer

var enabled: bool:
	get:
		return SaveData.mic_enabled

var sensitivity: float:
	get:
		return SaveData.mic_sensitivity


func start() -> void:
	if is_available or not SaveData.mic_enabled:
		return
	if not ProjectSettings.get_setting("audio/driver/enable_input", false):
		push_warning("MicInput: enable Project Settings > Audio > Driver > Enable Input.")
		return
	if not OS.has_feature("web") and AudioServer.get_input_device_list().is_empty():
		return
	var bus_index := AudioServer.get_bus_index(BUS_NAME)
	if bus_index == -1:
		push_warning("MicInput: the MicCapture bus is missing from the audio bus layout.")
		return
	capture = AudioServer.get_bus_effect(bus_index, 0) as AudioEffectCapture
	mic_player.play()
	is_available = true


func _process(delta: float) -> void:
	if not is_available or not enabled:
		level = move_toward(level, 0.0, delta * 4.0)
		return
	var target := read_loudness()
	if target >= level:
		level = target
	else:
		level = move_toward(level, target, delta * 3.0)


func read_loudness() -> float:
	var frames := capture.get_frames_available()
	if frames <= 0:
		return 0.0
	var samples := capture.get_buffer(frames)
	var total := 0.0
	for sample in samples:
		var mono := (sample.x + sample.y) * 0.5
		total += mono * mono
	var rms := sqrt(total / float(samples.size()))
	raw_db = linear_to_db(maxf(rms, 0.00001))
	var loud_db := lerpf(LOUD_DB_MIN_SENSITIVITY, LOUD_DB_MAX_SENSITIVITY, sensitivity)
	var quiet_db := loud_db - DYNAMIC_RANGE_DB
	return clampf(inverse_lerp(quiet_db, loud_db, raw_db), 0.0, 1.0)


func set_enabled(value: bool) -> void:
	SaveData.set_mic_enabled(value)
	if value:
		start()


func set_sensitivity(value: float) -> void:
	SaveData.set_mic_sensitivity(value)


func calibrate_from_db(peak_db: float) -> void:
	var wanted_loud_db := peak_db + 3.0
	set_sensitivity(clampf(inverse_lerp(LOUD_DB_MIN_SENSITIVITY, LOUD_DB_MAX_SENSITIVITY, wanted_loud_db), 0.0, 1.0))
