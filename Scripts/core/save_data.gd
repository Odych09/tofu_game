extends Node

const SAVE_PATH := "user://tofu_save.cfg"
const RANK_ORDER := ["D", "C", "B", "A", "S", "11"]
const SAVE_DELAY := 0.4

var config := ConfigFile.new()
var volume := 0.8
var music_volume := 0.8
var sfx_volume := 1.0
var fullscreen := not OS.has_feature("web")
var crt_enabled := true
var mic_enabled := true
var mic_sensitivity := 0.5
var last_world := 0
var has_seen_intro := false
var save_queued := false


func _ready() -> void:
	config.load(SAVE_PATH)
	volume = config.get_value("settings", "volume", volume)
	music_volume = config.get_value("settings", "music_volume", music_volume)
	sfx_volume = config.get_value("settings", "sfx_volume", sfx_volume)
	fullscreen = config.get_value("settings", "fullscreen", fullscreen)
	crt_enabled = config.get_value("settings", "crt", crt_enabled)
	mic_enabled = config.get_value("mic", "enabled", mic_enabled)
	mic_sensitivity = config.get_value("mic", "sensitivity", mic_sensitivity)
	last_world = config.get_value("menu", "last_world", last_world)
	has_seen_intro = config.get_value("story", "intro_seen", false)
	apply_volumes()
	if not OS.has_feature("web"):
		apply_fullscreen()


func save() -> void:
	config.save(SAVE_PATH)


func queue_save() -> void:
	if save_queued:
		return
	save_queued = true
	await get_tree().create_timer(SAVE_DELAY).timeout
	save_queued = false
	save()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	config.set_value("settings", "volume", volume)
	apply_volumes()
	queue_save()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	config.set_value("settings", "music_volume", music_volume)
	apply_volumes()
	queue_save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	config.set_value("settings", "sfx_volume", sfx_volume)
	apply_volumes()
	queue_save()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	config.set_value("settings", "fullscreen", fullscreen)
	apply_fullscreen()
	queue_save()


func set_crt(value: bool) -> void:
	crt_enabled = value
	config.set_value("settings", "crt", crt_enabled)
	queue_save()


func set_mic_enabled(value: bool) -> void:
	mic_enabled = value
	config.set_value("mic", "enabled", mic_enabled)
	queue_save()


func set_mic_sensitivity(value: float) -> void:
	mic_sensitivity = clampf(value, 0.0, 1.0)
	config.set_value("mic", "sensitivity", mic_sensitivity)
	queue_save()


func set_last_world(value: int) -> void:
	last_world = value
	config.set_value("menu", "last_world", last_world)
	queue_save()


func mark_intro_seen() -> void:
	has_seen_intro = true
	config.set_value("story", "intro_seen", true)
	save()


func apply_volumes() -> void:
	apply_bus_volume("Master", volume)
	apply_bus_volume("Music", music_volume)
	apply_bus_volume("SFX", sfx_volume)


func apply_bus_volume(bus_name: String, linear_volume: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		return
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear_volume, 0.0001)))
	AudioServer.set_bus_mute(bus_index, linear_volume <= 0.0)


func apply_fullscreen() -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func get_best(path: String) -> Dictionary:
	var section := "level:" + path
	return {
		"time": config.get_value(section, "time", -1.0),
		"score": config.get_value(section, "score", 0),
		"rank": config.get_value(section, "rank", ""),
	}


func record_level(path: String, results: Dictionary) -> void:
	if Cheats.blocks_records():
		return
	var section := "level:" + path
	var best := get_best(path)
	if best.time < 0.0 or results.time < best.time:
		config.set_value(section, "time", results.time)
	config.set_value(section, "score", maxi(best.score, results.final_score))
	if RANK_ORDER.find(results.rank) >= RANK_ORDER.find(best.rank):
		config.set_value(section, "rank", results.rank)
	save()
	Achievements.on_level_completed(path, results)


func add_kill() -> void:
	if Cheats.blocks_records():
		return
	var kills: int = config.get_value("stats", "kills", 0) + 1
	config.set_value("stats", "kills", kills)
	queue_save()
	Achievements.on_kills(kills)


func get_kills() -> int:
	return config.get_value("stats", "kills", 0)
