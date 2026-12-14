extends CanvasLayer

signal cutscene_started(cutscene_name: StringName)
signal cutscene_finished(cutscene_name: StringName)

const DIALOGUE_DIRECTORY := "res://resources/cutscenes"
const FRAME_DIRECTORY := "res://Assets/cutscenes"

const SOUND_PATHS := {
	"punch": "res://Audio/sfx/battle/hit_enemy.wav",
	"land": "res://Audio/sfx/land.mp3",
	"wall_bounce": "res://Audio/sfx/battle/bounce.wav",
}

const MUSIC_PATHS := {
	&"intro": "res://Audio/music/intro theme tofu.ogg",
	&"pre_bossfight": "res://Audio/music/pre-bossfight theme tofu.ogg",
	&"ending": "res://Audio/music/end theme tofu.ogg",
}

const MUSIC_VOLUME_DB := -8.0
const MUSIC_SILENT_DB := -40.0
const MUSIC_FADE_TIME := 1.0

@onready var backdrop: ColorRect = $Backdrop
@onready var frame_image: TextureRect = $FrameCenter/Frame
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer
@onready var music_player: AudioStreamPlayer = $MusicPlayer

var _is_playing := false
var _frozen_player: CharacterBody2D
var _player_process_mode := Node.PROCESS_MODE_INHERIT
var _sound_cache: Dictionary = {}
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	DialFox.register_command("cutscene_frame", _show_frame_event)
	DialFox.register_command("cutscene_sfx", _play_sfx_event)


func _exit_tree() -> void:
	DialFox.unregister_command("cutscene_frame")
	DialFox.unregister_command("cutscene_sfx")
	if is_instance_valid(_music_tween):
		_music_tween.kill()
	music_player.stop()


func play(cutscene_name: StringName) -> void:
	if _is_playing:
		push_warning("CutscenePlayer: a cutscene is already playing.")
		return
	if DialFox.is_active:
		push_warning("CutscenePlayer: cannot start while another dialogue is active.")
		return

	var dialogue_path := DIALOGUE_DIRECTORY.path_join("%s.dlg" % String(cutscene_name))
	if not FileAccess.file_exists(dialogue_path):
		push_error("CutscenePlayer: cutscene '%s' was not found." % cutscene_name)
		return

	_is_playing = true
	_freeze_player()
	_start_cutscene_music(cutscene_name)

	frame_image.texture = null
	backdrop.modulate = Color(1.0, 1.0, 1.0, 0.0)
	frame_image.modulate = Color(1.0, 1.0, 1.0, 0.0)
	visible = true
	cutscene_started.emit(cutscene_name)

	await _play_animation(&"fade_in")
	if not DialFox.start(dialogue_path):
		await _close_cutscene(cutscene_name)
		return

	await DialFox.dialogue_finished
	await _close_cutscene(cutscene_name)


func _start_cutscene_music(cutscene_name: StringName) -> void:
	var music_path: String = MUSIC_PATHS.get(cutscene_name, "")
	if music_path.is_empty():
		return

	var music_stream := load(music_path) as AudioStream
	if music_stream == null:
		push_warning("CutscenePlayer: failed to load music '%s'." % music_path)
		return

	var ogg_stream := music_stream as AudioStreamOggVorbis
	if ogg_stream != null:
		ogg_stream.loop = true

	if is_instance_valid(_music_tween):
		_music_tween.kill()

	music_player.stop()
	music_player.stream = music_stream
	music_player.volume_db = MUSIC_SILENT_DB
	music_player.play()

	_music_tween = create_tween()
	_music_tween.tween_property(music_player, "volume_db", MUSIC_VOLUME_DB, MUSIC_FADE_TIME)


func _stop_cutscene_music() -> void:
	if not music_player.playing:
		return

	if is_instance_valid(_music_tween):
		_music_tween.kill()

	_music_tween = create_tween()
	_music_tween.tween_property(music_player, "volume_db", MUSIC_SILENT_DB, MUSIC_FADE_TIME)
	await _music_tween.finished
	music_player.stop()


func _show_frame_event(args: Array) -> void:
	if args.is_empty():
		return

	var frame_name := String(args[0])
	if frame_name.contains("/") or frame_name.contains("\\") or frame_name.contains(".."):
		push_warning("CutscenePlayer: invalid frame name '%s'." % frame_name)
		return

	var frame_path := FRAME_DIRECTORY.path_join("%s.png" % frame_name)
	if not ResourceLoader.exists(frame_path):
		push_warning("CutscenePlayer: frame '%s' was not found." % frame_path)
		return

	var next_frame := load(frame_path) as Texture2D
	if next_frame == null:
		push_warning("CutscenePlayer: could not load frame '%s'." % frame_path)
		return

	if frame_image.texture != null:
		await _play_animation(&"frame_out")

	frame_image.texture = next_frame
	frame_image.modulate = Color(1.0, 1.0, 1.0, 0.0)
	await _play_animation(&"frame_in")

	if args.size() > 1:
		var hold_time := maxf(float(args[1]), 0.0)
		if hold_time > 0.0:
			await get_tree().create_timer(hold_time).timeout


func _play_sfx_event(args: Array) -> void:
	if args.is_empty():
		return

	var sound_name := String(args[0])
	if not SOUND_PATHS.has(sound_name):
		push_warning("CutscenePlayer: unknown sound '%s'." % sound_name)
		return

	var stream: AudioStream = _sound_cache.get(sound_name) as AudioStream
	if stream == null:
		stream = load(SOUND_PATHS[sound_name]) as AudioStream
		if stream == null:
			push_warning("CutscenePlayer: failed to load sound '%s'." % sound_name)
			return
		_sound_cache[sound_name] = stream

	sfx_player.stop()
	sfx_player.stream = stream
	sfx_player.play()


func _play_animation(animation_name: StringName) -> void:
	animation_player.play(animation_name)
	await animation_player.animation_finished


func _freeze_player() -> void:
	_frozen_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not is_instance_valid(_frozen_player):
		return

	_player_process_mode = _frozen_player.process_mode
	_frozen_player.velocity = Vector2.ZERO
	_frozen_player.process_mode = Node.PROCESS_MODE_DISABLED


func _restore_player() -> void:
	if is_instance_valid(_frozen_player):
		_frozen_player.velocity = Vector2.ZERO
		_frozen_player.process_mode = _player_process_mode
	_frozen_player = null


func _close_cutscene(cutscene_name: StringName) -> void:
	await _play_animation(&"fade_out")
	await _stop_cutscene_music()

	sfx_player.stop()
	frame_image.texture = null
	visible = false
	_restore_player()
	_is_playing = false
	cutscene_finished.emit(cutscene_name)
