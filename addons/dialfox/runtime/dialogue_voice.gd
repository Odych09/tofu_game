#my math teacher will be so proud of me after seing the math used here, lucky for me i live in a world where getting info and learning is very easy

@tool
class_name DialogueVoice
extends Node


var muted: bool = false:
	set(value):
		muted = value
		if muted:
			stop_clip()
			if _music:
				_music.stream_paused = true
		elif _music:
			_music.stream_paused = false

var bus: StringName = &"Master":
	set(value):
		bus = value
		for p in _all_players():
			p.bus = value

var _blips: Array[AudioStreamPlayer] = []
var _clip: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_tween: Tween
var _next: int = 0
var _cache: Dictionary = {}


func _ready() -> void:
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_blips.append(p)
	_clip = AudioStreamPlayer.new()
	_clip.bus = bus
	add_child(_clip)
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = bus
	add_child(_sfx)
	_music = AudioStreamPlayer.new()
	_music.bus = bus
	_music.stream_paused = muted
	add_child(_music)


func _all_players() -> Array[AudioStreamPlayer]:
	var all: Array[AudioStreamPlayer] = _blips.duplicate()
	for p in [_clip, _sfx, _music]:
		if p:
			all.append(p)
	return all


func play_blip(speaker: DialogueSpeaker, pitch_mult: float = 1.0) -> void:
	if muted or _blips.is_empty():
		return
	var stream: AudioStream
	var base_pitch := 1.0
	var variance := 0.1
	var volume := -8.0
	if speaker == null:
		stream = _generated(DialogueSpeaker.BlipWave.SQUARE, 330.0)
	else:
		var custom: Array[AudioStream] = []
		for s in speaker.blip_sounds:
			if s != null:
				custom.append(s)
		if custom.is_empty():
			stream = _generated(speaker.blip_wave, speaker.blip_frequency)
		else:
			stream = custom.pick_random()
		base_pitch = speaker.blip_pitch
		variance = speaker.blip_pitch_variance
		volume = speaker.blip_volume_db
	var p := _blips[_next]
	_next = (_next + 1) % _blips.size()
	p.stream = stream
	p.pitch_scale = maxf(0.1, base_pitch * pitch_mult * (1.0 + randf_range(-variance, variance)))
	p.volume_db = volume
	p.play()


func play_clip(stream: AudioStream) -> void:
	if stream == null or muted or _clip == null:
		return
	_clip.stream = stream
	_clip.play()


func stop_clip() -> void:
	if _clip:
		_clip.stop()


func play_sfx(stream: AudioStream, pitch: float = 1.0) -> void:
	if stream == null or muted or _sfx == null:
		return
	_sfx.stream = stream
	_sfx.pitch_scale = pitch
	_sfx.play()


func play_music(stream: AudioStream, volume_db: float = -6.0, fade: float = 0.6) -> void:
	if _music == null or stream == null:
		return
	if _music.playing and _music.stream == stream:
		return
	if "loop" in stream:
		stream.set("loop", true)
	elif "loop_mode" in stream:
		stream.set("loop_mode", AudioStreamWAV.LOOP_FORWARD)
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music.stream = stream
	_music.volume_db = -60.0 if fade > 0.0 else volume_db
	_music.stream_paused = muted
	_music.play()
	if fade > 0.0:
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", volume_db, fade)


func stop_music(fade: float = 0.6) -> void:
	if _music == null or not _music.playing:
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if fade <= 0.0:
		_music.stop()
		return
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -60.0, fade)
	_music_tween.tween_callback(_music.stop)


func is_music_playing() -> bool:
	return _music != null and _music.playing


func _generated(wave: int, freq: float) -> AudioStreamWAV:
	var key := "%d_%d" % [wave, int(freq)]
	if not _cache.has(key):
		_cache[key] = make_blip(wave, freq)
	return _cache[key]


static func make_blip(wave: int, freq: float, duration: float = 0.07) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var phase := fposmod(t * freq, 1.0)
		var s := 0.0
		match wave:
			DialogueSpeaker.BlipWave.SQUARE: s = 1.0 if phase < 0.5 else -1.0
			DialogueSpeaker.BlipWave.TRIANGLE: s = 4.0 * absf(phase - 0.5) - 1.0
			DialogueSpeaker.BlipWave.SINE: s = sin(TAU * phase)
			_: s = randf() * 2.0 - 1.0
		var attack := minf(float(i) / 60.0, 1.0)
		var decay := pow(1.0 - float(i) / count, 1.6)
		data.encode_s16(i * 2, int(clampf(s * attack * decay * 0.45, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
