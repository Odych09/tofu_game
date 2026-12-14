class_name PlayerSfx
extends Node2D

const STATE_NORMAL := 0
const STATE_SLIDING := 1
const STATE_ZIPLINING := 3

@export var pitch_variation := 0.06
@export var footstep_min_speed := 450.0
@export var footstep_interval_slow := 0.34
@export var footstep_interval_fast := 0.18
@export var footstep_fast_speed := 2000.0
@export var land_min_impact := 450.0
@export var heavy_punch_power := 0.8

@onready var jump_sound: AudioStreamPlayer2D = $Jump
@onready var land_sound: AudioStreamPlayer2D = $Land
@onready var slide_start_sound: AudioStreamPlayer2D = $SlideStart
@onready var slide_loop_sound: AudioStreamPlayer2D = $SlideLoop
@onready var wall_bounce_sound: AudioStreamPlayer2D = $WallBounce
@onready var zipline_grab_sound: AudioStreamPlayer2D = $ZiplineGrab
@onready var zipline_loop_sound: AudioStreamPlayer2D = $ZiplineLoop
@onready var zipline_release_sound: AudioStreamPlayer2D = $ZiplineRelease
@onready var footstep_sound: AudioStreamPlayer2D = $Footstep
@onready var punch_light_sound: AudioStreamPlayer2D = $PunchLight
@onready var punch_heavy_sound: AudioStreamPlayer2D = $PunchHeavy
@onready var punch_hit_sound: AudioStreamPlayer2D = $PunchHit
@onready var hurt_sound: AudioStreamPlayer2D = $Hurt
@onready var speed_up_sound: AudioStreamPlayer2D = $SpeedUp
@onready var slam_land_sound: AudioStreamPlayer2D = $SlamLand
@onready var punch_dry_sound: AudioStreamPlayer2D = $PunchDry

var player: CharacterBody2D
var base_pitches := {}
var footstep_timer := 0.0


func _ready() -> void:
	player = get_parent() as CharacterBody2D
	if player == null:
		set_physics_process(false)
		return
	for slot in get_children():
		base_pitches[slot] = slot.pitch_scale
	connect_signals.call_deferred()


func connect_signals() -> void:
	player.jumped.connect(play_slot.bind(jump_sound))
	player.landed.connect(on_landed)
	player.slide_started.connect(play_slot.bind(slide_start_sound))
	player.zipline_grabbed.connect(play_slot.bind(zipline_grab_sound))
	player.zipline_released.connect(play_slot.bind(zipline_release_sound))
	player.wall_bounced.connect(func(_impact: float, _direction: float) -> void: play_slot(wall_bounce_sound))
	player.speed_tier_changed.connect(on_speed_tier_changed)

	var punch := player.get_node_or_null("PunchController") as PunchController
	if punch:
		punch.punched.connect(on_punched)
		punch.hit_something.connect(func(_target: Node) -> void: play_slot(punch_hit_sound))
		punch.slam_landed.connect(func(_strength: float) -> void: play_slot(slam_land_sound))
		punch.punch_fizzled.connect(play_slot.bind(punch_dry_sound))

	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.player_died.connect(play_slot.bind(hurt_sound))


func _physics_process(delta: float) -> void:
	update_loop(slide_loop_sound, player.state == STATE_SLIDING)
	update_loop(zipline_loop_sound, player.state == STATE_ZIPLINING)
	update_footsteps(delta)


func update_footsteps(delta: float) -> void:
	var speed := absf(player.velocity.x)
	var is_running: bool = player.is_on_floor() and player.state == STATE_NORMAL and speed > footstep_min_speed
	if not is_running:
		footstep_timer = 0.0
		return
	footstep_timer -= delta
	if footstep_timer <= 0.0:
		footstep_timer = lerpf(footstep_interval_slow, footstep_interval_fast, clampf(speed / footstep_fast_speed, 0.0, 1.0))
		play_slot(footstep_sound)


func update_loop(slot: AudioStreamPlayer2D, should_play: bool) -> void:
	if slot.stream == null:
		return
	if should_play and not slot.playing:
		slot.play()
	elif not should_play and slot.playing:
		slot.stop()


func on_landed(impact_speed: float) -> void:
	if impact_speed >= land_min_impact:
		play_slot(land_sound)


func on_speed_tier_changed(tier: int) -> void:
	if tier > 0:
		play_slot(speed_up_sound)


func on_punched(power: float, _direction: Vector2) -> void:
	play_slot(punch_heavy_sound if power >= heavy_punch_power else punch_light_sound)


func play_slot(slot: AudioStreamPlayer2D) -> void:
	if slot.stream == null:
		return
	var base_pitch: float = base_pitches[slot]
	slot.pitch_scale = base_pitch * (1.0 + randf_range(-pitch_variation, pitch_variation))
	slot.play()
