extends TvPage

const CALIBRATION_TIME := 3.0
const QUIET_FLOOR_DB := -45.0

@onready var master_row: SettingSlider = %MasterRow
@onready var music_row: SettingSlider = %MusicRow
@onready var sfx_row: SettingSlider = %SfxRow
@onready var fullscreen_row: SettingToggle = %FullscreenRow
@onready var crt_row: SettingToggle = %CrtRow
@onready var mic_row: SettingToggle = %MicRow
@onready var mic_sensitivity_row: SettingSlider = %MicSensitivityRow
@onready var mic_meter: ProgressBar = %MicMeter
@onready var mic_status_label: Label = %MicStatusLabel
@onready var calibrate_button: Button = %CalibrateButton
@onready var back_button: Button = %BackButton

var calibration_time_left := 0.0
var calibration_peak_db := -80.0


func _ready() -> void:
	master_row.value_changed.connect(SaveData.set_volume)
	music_row.value_changed.connect(SaveData.set_music_volume)
	sfx_row.value_changed.connect(SaveData.set_sfx_volume)
	fullscreen_row.toggled.connect(SaveData.set_fullscreen)
	crt_row.toggled.connect(SaveData.set_crt)
	mic_row.toggled.connect(MicInput.set_enabled)
	mic_sensitivity_row.value_changed.connect(MicInput.set_sensitivity)
	calibrate_button.pressed.connect(start_calibration)
	back_button.pressed.connect(back_requested.emit)


func refresh() -> void:
	master_row.set_value_silent(SaveData.volume)
	music_row.set_value_silent(SaveData.music_volume)
	sfx_row.set_value_silent(SaveData.sfx_volume)
	fullscreen_row.set_on_silent(SaveData.fullscreen)
	crt_row.set_on_silent(SaveData.crt_enabled)
	mic_row.set_on_silent(SaveData.mic_enabled)
	mic_sensitivity_row.set_value_silent(SaveData.mic_sensitivity)
	MicInput.start()


func focus_first() -> void:
	master_row.slider.grab_focus()


func _process(delta: float) -> void:
	if not visible:
		return
	mic_meter.value = MicInput.level
	if calibration_time_left > 0.0:
		update_calibration(delta)
	else:
		update_status()


func update_status() -> void:
	if not SaveData.mic_enabled:
		mic_status_label.text = "MIC IS OFF - KEYBOARD AND PAD STILL WORK"
	elif not MicInput.is_available:
		mic_status_label.text = "NO MIC FOUND OR ACCESS BLOCKED"
	else:
		mic_status_label.text = "MAKE SOME NOISE TO TEST IT"


func start_calibration() -> void:
	if not SaveData.mic_enabled or not MicInput.is_available:
		UiSounds.play_error()
		return
	calibration_time_left = CALIBRATION_TIME
	calibration_peak_db = -80.0


func update_calibration(delta: float) -> void:
	calibration_time_left -= delta
	mic_status_label.text = "SCREAM YOUR LOUDEST!  %d" % ceili(calibration_time_left)
	if MicInput.raw_db > QUIET_FLOOR_DB:
		calibration_peak_db = maxf(calibration_peak_db, MicInput.raw_db)
	if calibration_time_left > 0.0:
		return
	if calibration_peak_db > QUIET_FLOOR_DB:
		MicInput.calibrate_from_db(calibration_peak_db)
		mic_sensitivity_row.set_value_silent(SaveData.mic_sensitivity)
