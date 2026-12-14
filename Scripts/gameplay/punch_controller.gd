
extends Node2D
class_name PunchController

signal charge_changed(amount: float)
signal punched(power: float, direction: Vector2)
signal hit_something(target)
signal air_punches_changed(left: int, maximum: int)
signal slam_landed(strength: float)
signal punch_fizzled

enum State {
	IDLE,
	CHARGING,
	PUNCHING,
}

const PUNCH_IMPACT_SCENE := preload("res://Scenes/entities/punch_impact.tscn")
const SLAM_DUST_SCENE := preload("res://Scenes/entities/slam_dust.tscn")

@export_group("Input")
@export var use_microphone := true
@export var voice_trigger_level := 0.3
@export var voice_release_grace := 0.08
@export var input_buffer_time := 0.12

@export_group("Charge")
@export var max_charge_time := 0.72
@export var quick_punch_time := 0.2
@export var quick_punch_power := 0.38

@export_group("Air Budget")
@export var max_air_punches := 2

@export_group("Damage")
@export var speed_damage_bonus := 0.55
@export var slow_punch_time := 0.13
@export var fast_punch_time := 0.075

@export_group("Hitbox")
@export var reach := 145.0
@export var width := 100.0
@export var origin_offset := 18.0

@export_group("Forward Punch")
@export var burst_speed_min := 1600.0
@export var burst_speed_max := 1950.0
@export var reverse_burst_scale := 0.85
@export var hit_followthrough_speed := 350.0
@export var punch_speed_cap := 2600.0

@export_group("Uppercut")
@export var uppercut_min_speed := 900.0
@export var uppercut_max_speed := 1500.0
@export var uppercut_forward_boost := 250.0
@export var uppercut_forward_cap := 1500.0

@export_group("Slam and Pogo")
@export var slam_min_speed := 1800.0
@export var slam_max_speed := 2600.0
@export var slam_keep_horizontal := 0.8
@export var pogo_target_min_speed := 1400.0
@export var pogo_target_max_speed := 1900.0
@export var pogo_floor_min_speed := 1000.0
@export var pogo_floor_max_speed := 1400.0
@export var pogo_floor_decay := 0.75
@export var pogo_floor_cutoff := 600.0

@export_group("Feel")
@export var cooldown := 0.15
@export var hit_recovery := 0.045
@export var hit_stop_time := 0.05

@onready var fist: Node2D = $Fist
@onready var hitbox: Area2D = $Hitbox
@onready var hit_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var burst: CPUParticles2D = $Burst
@onready var pips: Node2D = $Pips
@onready var pip_animation: AnimationPlayer = $Pips/AnimationPlayer

var player

var state := State.IDLE
var hold_time := 0.0
var charge := 0.0
var peak_voice := 0.0
var release_timer := 0.0
var cooldown_timer := 0.0
var punch_timer := 0.0
var buffered_press_timer := 0.0
var charging_from_voice := false
var jump_hold_is_stale := false
var was_full := false

var move_strength := 0.0
var damage_power := 0.0
var punch_direction := Vector2.RIGHT
var started_in_air := false
var moves_player := false
var has_launched := false
var slam_fall_active := false
var connected_hit := false
var refunded_this_punch := false
var already_hit: Array = []

var air_punches_left := 0
var floor_pogo_streak := 0
var grounded_time := 0.0

var fist_tween: Tween


func _ready() -> void:
	player = get_parent()
	MicInput.start()

	fist.visible = false
	hit_shape.disabled = true

	if hit_shape.shape != null:
		hit_shape.shape = hit_shape.shape.duplicate()

	air_punches_left = max_air_punches
	update_pips()


func _physics_process(delta: float) -> void:
	if not player.is_physics_processing():
		cancel_punch()
		return

	if Input.is_action_just_pressed("attack"):
		buffered_press_timer = input_buffer_time

	buffered_press_timer = maxf(buffered_press_timer - delta, 0.0)

	if not Input.is_action_pressed("jump"):
		jump_hold_is_stale = false

	if player.is_ziplining():
		if not Input.is_action_just_pressed("attack"):
			cancel_punch()
			return
		player.release_zipline(false)

	update_air_budget(delta)
	cooldown_timer = maxf(cooldown_timer - delta, 0.0)

	match state:
		State.IDLE:
			process_idle()
		State.CHARGING:
			process_charging(delta)
		State.PUNCHING:
			process_punching(delta)


func update_air_budget(delta: float) -> void:
	pips.visible = not player.was_on_floor or air_punches_left < max_air_punches

	if not player.was_on_floor:
		grounded_time = 0.0
		return

	grounded_time += delta

	if grounded_time > 0.3:
		floor_pogo_streak = 0

	refill_charges()


func refill_charges() -> void:
	if air_punches_left == max_air_punches:
		return

	air_punches_left = max_air_punches
	update_pips()
	pip_animation.play(&"refill")


func spend_charge() -> void:
	air_punches_left -= 1
	update_pips()
	pip_animation.play(&"spend")


func update_pips() -> void:
	for pip in pips.get_children():
		if pip is Sprite2D:
			pip.modulate.a = 1.0 if pip.get_index() < air_punches_left else 0.25

	air_punches_changed.emit(air_punches_left, max_air_punches)


func cancel_punch() -> void:
	slam_fall_active = false

	if state == State.IDLE:
		return

	state = State.IDLE
	connected_hit = false
	fist.visible = false
	hit_shape.set_deferred("disabled", true)
	charge_changed.emit(0.0)


func get_voice_level() -> float:
	if use_microphone and MicInput.is_available and MicInput.enabled:
		return MicInput.level

	return 0.0


func process_idle() -> void:
	if cooldown_timer > 0.0:
		return

	var voice := get_voice_level()
	var voice_started := voice >= voice_trigger_level
	var attack_held := Input.is_action_pressed("attack")

	if attack_held or voice_started:
		start_charge(voice_started and not attack_held)
	elif buffered_press_timer > 0.0:
		start_charge(false)
		hold_time = 0.0
		release_punch()


func start_charge(from_voice: bool) -> void:
	state = State.CHARGING
	hold_time = 0.0
	charge = 0.0
	peak_voice = 0.0
	release_timer = 0.0
	was_full = false
	buffered_press_timer = 0.0
	charging_from_voice = from_voice
	jump_hold_is_stale = Input.is_action_pressed("jump") and not player.is_on_floor()
	fist.visible = true


func process_charging(delta: float) -> void:
	var voice := get_voice_level()
	var key_held := Input.is_action_pressed("attack")
	var voice_on := voice >= voice_trigger_level * 0.7

	hold_time += delta
	peak_voice = maxf(peak_voice, voice)

	if key_held:
		charge = maxf(charge, clampf(hold_time / max_charge_time, 0.0, 1.0))

	if voice_on:
		charge = clampf(charge + delta * (0.5 + voice) / max_charge_time, 0.0, 1.0)

	if key_held or voice_on:
		release_timer = 0.0
	else:
		release_timer += delta

	var grace := voice_release_grace if charging_from_voice else 0.0

	if release_timer > 0.0 and release_timer >= grace:
		release_punch()
		return

	update_charge_visuals()
	charge_changed.emit(charge)


func aim_direction() -> Vector2:
	var direction := Input.get_vector(
		"move_left",
		"move_right",
		"jump",
		"slide"
	)

	if direction.length_squared() > 0.01:
		return direction.normalized()

	if Input.is_action_pressed("slide") and not player.is_on_floor():
		return Vector2.DOWN

	if Input.is_action_pressed("jump") and not jump_hold_is_stale:
		return Vector2.UP

	var dir_x := -1.0 if float(player.facing_direction) < 0.0 else 1.0
	return Vector2(dir_x, 0.0)


func apply_fist_orientation(dir: Vector2, mag: float) -> void:
	fist.rotation = dir.angle()
	var flip_y := -1.0 if dir.x < -0.01 else 1.0
	fist.scale = Vector2(mag, mag * flip_y)


func release_punch() -> void:
	var strength := 0.0

	if hold_time < quick_punch_time:
		strength = quick_punch_power + peak_voice * 0.25
	else:
		strength = maxf(charge, quick_punch_power)

	move_strength = clampf(strength, 0.0, 1.0)

	var speed_ratio := clampf(absf(player.velocity.x) / player.max_horizontal_speed, 0.0, 1.0)
	damage_power = move_strength * (1.0 + speed_damage_bonus * speed_ratio)

	charge_changed.emit(0.0)
	start_punch(speed_ratio)


func start_punch(speed_ratio: float) -> void:
	state = State.PUNCHING
	punch_direction = aim_direction()
	punch_timer = lerpf(slow_punch_time, fast_punch_time, speed_ratio)
	started_in_air = not player.is_on_floor()
	has_launched = false
	slam_fall_active = false
	connected_hit = false
	refunded_this_punch = false
	already_hit.clear()

	var launches_upward := punch_direction.y < -0.5
	moves_player = true

	if started_in_air or launches_upward:
		moves_player = air_punches_left > 0
		if moves_player:
			spend_charge()

	var length := reach * (0.8 + 0.4 * move_strength)
	var rectangle := hit_shape.shape as RectangleShape2D

	if rectangle != null:
		rectangle.size = Vector2(length, width)

	hit_shape.rotation = punch_direction.angle()
	hit_shape.position = punch_direction * (origin_offset + length * 0.5)
	hit_shape.set_deferred("disabled", false)

	if moves_player:
		apply_punch_movement()
		punched.emit(damage_power, punch_direction)
	else:
		punch_fizzled.emit()

	play_punch_effects(length)


func refresh_after_hit() -> void:
	cooldown_timer = minf(cooldown_timer, hit_recovery)

	if refunded_this_punch:
		return

	refunded_this_punch = true

	if air_punches_left < max_air_punches:
		air_punches_left += 1
		update_pips()
		pip_animation.play(&"refill")


func apply_punch_movement() -> void:
	if punch_direction.y < -0.5 and absf(punch_direction.x) < 0.5:
		apply_uppercut()
	elif punch_direction.y > 0.5 and absf(punch_direction.x) < 0.5:
		apply_slam()
	else:
		apply_directional_burst()


func apply_directional_burst() -> void:
	var direction := punch_direction.normalized()
	var target_speed := lerpf(burst_speed_min, burst_speed_max, move_strength)

	if direction.x * player.velocity.x < 0.0:
		target_speed *= reverse_burst_scale

	var current_speed = player.velocity.dot(direction)

	if current_speed >= target_speed:
		return

	var impulse = direction * (target_speed - current_speed)
	player.add_impulse(impulse, 0.0)


func apply_uppercut() -> void:
	var lift := lerpf(uppercut_min_speed, uppercut_max_speed, move_strength)
	player.velocity.y = minf(player.velocity.y, -lift)

	var forward_speed: float = player.velocity.x * player.facing_direction
	var room_left := uppercut_forward_cap - forward_speed

	if room_left > 0.0:
		var assist := minf(uppercut_forward_boost * move_strength, room_left)
		player.add_impulse(Vector2(player.facing_direction * assist, 0.0), 0.0)

	player.jump_cut_enabled = false
	player.coyote_timer = 0.0
	player.launch_pending = true


func apply_slam() -> void:
	if not started_in_air:
		return

	var slam_speed := lerpf(slam_min_speed, slam_max_speed, move_strength)
	player.velocity.y = maxf(player.velocity.y, slam_speed)
	player.velocity.x *= slam_keep_horizontal
	player.jump_cut_enabled = false
	slam_fall_active = true


func is_slam_active() -> bool:
	return slam_fall_active


func on_player_landed(_impact_speed: float) -> void:
	if is_slam_active():
		connected_hit = true
		launch_after_slam(true)


func process_punching(delta: float) -> void:
	punch_timer -= delta
	check_hits()

	if punch_timer <= 0.0:
		end_punch()


func end_punch() -> void:
	hit_shape.set_deferred("disabled", true)
	state = State.IDLE
	cooldown_timer = hit_recovery if connected_hit else cooldown
	connected_hit = false
	refunded_this_punch = false


func check_hits() -> void:
	for body in hitbox.get_overlapping_bodies():
		try_hit(body)

	for area in hitbox.get_overlapping_areas():
		try_hit(area)


func try_hit(target: Node) -> void:
	if target == player or target in already_hit:
		return

	already_hit.append(target)

	if target.has_method("take_punch"):
		var connected: bool = target.take_punch(damage_power, punch_direction, player)

		if connected:
			connected_hit = true
			on_punch_connected(target)
		return

	if (target is StaticBody2D or target is AnimatableBody2D) and punch_direction.y > 0.5 and moves_player:
		connected_hit = true
		launch_after_slam(true)


func on_punch_connected(target: Node) -> void:
	refresh_after_hit()
	floor_pogo_streak = 0

	player.camera.shake(5.0 + 8.0 * move_strength)
	player.hit_stop(hit_stop_time * (0.5 + move_strength))
	spawn_impact(target)

	if punch_direction.y > 0.5 and absf(punch_direction.x) < 0.5:
		launch_after_slam(false)
	elif punch_direction.y < -0.5 and absf(punch_direction.x) < 0.5:
		player.velocity.y = minf(player.velocity.y, -uppercut_min_speed)
	else:
		add_hit_followthrough()

	var manager := LevelUtils.get_manager(get_tree())

	if manager:
		manager.register_action("PUNCH", 50)

	hit_something.emit(target)


func add_hit_followthrough() -> void:
	var direction := punch_direction.normalized()
	var speed_along_punch = player.velocity.dot(direction)
	var target_speed := minf(
		maxf(speed_along_punch, 0.0) + hit_followthrough_speed,
		punch_speed_cap
	)

	if target_speed > speed_along_punch:
		player.add_impulse(direction * (target_speed - speed_along_punch), 0.0)


func launch_after_slam(on_floor: bool) -> void:
	if has_launched or not started_in_air:
		return

	has_launched = true
	slam_fall_active = false
	refresh_after_hit()

	var up_speed := 0.0

	if on_floor:
		up_speed = lerpf(pogo_floor_min_speed, pogo_floor_max_speed, move_strength)
		up_speed *= pow(pogo_floor_decay, floor_pogo_streak)
		floor_pogo_streak += 1
		spawn_slam_dust()
		slam_landed.emit(move_strength)
	else:
		up_speed = lerpf(pogo_target_min_speed, pogo_target_max_speed, move_strength)

	if up_speed < pogo_floor_cutoff:
		return

	player.launch(Vector2(player.velocity.x, -up_speed), 0.0)
	player.play_squash(Vector2(0.8, 1.3), 0.3)


func spawn_impact(target: Node) -> void:
	var impact := PUNCH_IMPACT_SCENE.instantiate() as Node2D
	player.get_parent().add_child(impact)

	var target_node := target as Node2D
	impact.global_position = target_node.global_position if target_node else hit_shape.global_position
	impact.scale = Vector2.ONE * (0.8 + 0.6 * move_strength)


func spawn_slam_dust() -> void:
	var dust := SLAM_DUST_SCENE.instantiate() as Node2D
	player.get_parent().add_child(dust)
	dust.global_position = player.global_position
	dust.scale = Vector2.ONE * (0.8 + 0.5 * move_strength)
	player.camera.shake(6.0 + 10.0 * move_strength)


func update_charge_visuals() -> void:
	var aim := aim_direction()
	apply_fist_orientation(aim, 0.8 + 0.6 * charge)

	var jitter := Vector2.ZERO

	if charge > 0.6:
		jitter = Vector2(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		) * (charge - 0.6) * 12.0

	fist.position = -aim * (origin_offset + 10.0) + jitter

	if charge >= 1.0 and not was_full:
		was_full = true
		player.play_effect(&"flash")
		player.camera.shake(3.0)


func play_punch_effects(length: float) -> void:
	var effect_scale := 1.0 if moves_player else 0.5
	var start_pos := punch_direction * origin_offset
	var peak_pos := punch_direction * (origin_offset + length * 0.8)
	var retract_pos := punch_direction * (origin_offset * 0.6)
	var tip_pos := punch_direction * (origin_offset + length)

	fist.visible = true
	apply_fist_orientation(punch_direction, 0.9 + 0.5 * move_strength)
	fist.position = start_pos

	if fist_tween:
		fist_tween.kill()

	fist_tween = create_tween()
	fist_tween.tween_property(fist, "position", peak_pos, 0.05) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	fist_tween.tween_interval(maxf(punch_timer - 0.05, 0.0))
	fist_tween.tween_property(fist, "position", retract_pos, 0.08)
	fist_tween.tween_callback(hide_fist)

	burst.position = tip_pos
	burst.direction = punch_direction
	burst.amount = 6 + int(18.0 * move_strength * effect_scale)
	burst.restart()

	player.camera.shake((2.0 + 6.0 * move_strength) * effect_scale)
	player.camera.kick(
		punch_direction,
		(14.0 + 30.0 * move_strength) * effect_scale,
		0.25
	)
	player.camera.punch_zoom((0.015 + 0.03 * move_strength) * effect_scale)

	if absf(punch_direction.y) < 0.5:
		player.play_squash(Vector2(1.35, 0.8), 0.25)
	else:
		player.play_squash(Vector2(0.8, 1.3), 0.25)

	if move_strength >= 0.95:
		player.play_effect(&"flash")


func hide_fist() -> void:
	if state != State.CHARGING:
		fist.visible = false
