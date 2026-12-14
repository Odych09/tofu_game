class_name MusicClock
extends AudioStreamPlayer
## The one clock the whole fight uses. Attacks wait on this instead of on timers,
## so they stay glued to the beat even if a frame hitches.

signal section_changed(section_name: StringName)

var time := 0.0
var running := false

var _wall_start_msec := 0
var _section: StringName = &""


func start_track() -> void:
	# The imported file loops. Duplicate it so we don't change the resource the platformer uses.
	var fresh_stream := stream.duplicate() as AudioStreamOggVorbis
	fresh_stream.loop = false
	stream = fresh_stream
	volume_db = 0.0
	pitch_scale = 1.0
	time = 0.0
	_wall_start_msec = Time.get_ticks_msec()
	running = true
	play()


## Skips the track to another point with a short fade-in so the cut doesn't pop.
func jump_to(target_time: float) -> void:
	pitch_scale = 1.0
	volume_db = -30.0
	_wall_start_msec = Time.get_ticks_msec() - int(target_time * 1000.0)
	time = target_time
	running = true
	play(target_time)
	create_tween().tween_property(self, "volume_db", 0.0, 0.4)


func fade_out(duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "volume_db", -40.0, duration)
	await tween.finished
	stop()


func wind_down(duration: float) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "pitch_scale", 0.25, duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "volume_db", -30.0, duration)
	await tween.finished
	stop()


func wait_until(target_time: float) -> void:
	while running and time < target_time:
		await get_tree().process_frame


func beat_to_time(start_time: float, beats: float) -> float:
	return start_time + beats * BattleTimeline.BEAT


func _process(delta: float) -> void:
	if not running:
		return
	var wall_time := (Time.get_ticks_msec() - _wall_start_msec) / 1000.0
	if playing:
		var audio_time := get_playback_position() + AudioServer.get_time_since_last_mix()
		audio_time -= AudioServer.get_output_latency()
		# If the audio device isn't advancing (dummy driver, hitching), trust the wall clock instead.
		time = audio_time if absf(audio_time - wall_time) < 0.3 else wall_time
	else:
		time = wall_time
	var section := BattleTimeline.section_at(time)
	if section != _section:
		_section = section
		section_changed.emit(section)
