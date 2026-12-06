extends CharacterBody2D

signal state_changed(old_state, new_state)
signal jumped
signal landed(impact_speed: float)
signal dashed(direction: float)
signal slide_started
signal zipline_grabbed
signal zipline_released
signal speed_tier_changed(tier)
signal wall_bounced(impact_speed: float, direction: float)

enum State {
	NORMAL,
	DASHING,
	SLIDING,
	CROUCHING,
	ZIPLINING,
}

enum SpeedTier {
	NORMAL,
	FAST,
	INSANE,
}

@export_group("Running")
@export var run_speed := 1200.0
@export var max_run_speed := 1300.0
@export var sprint_build_rate := 180.0
@export var ground_acceleration := 4500.0
@export var ground_turn_acceleration := 9000.0
@export var ground_friction := 4000.0

@export_group("Air Control")
@export var air_acceleration := 3800.0
@export var air_turn_acceleration := 7500.0
@export var air_friction := 400.0

@export_group("Momentum")
@export var ground_overspeed_deceleration := 2500.0
@export var air_overspeed_deceleration := 150.0
@export var max_horizontal_speed := 2600.0
@export var absolute_max_speed := 4500.0
@export var overspeed_limit_decay := 1500.0

@export_group("Jumping")
@export var jump_speed := 700.0
@export var rise_gravity := 2100.0
@export var fall_gravity := 3000.0
@export var max_fall_speed := 1800.0
@export var jump_release_gravity_multiplier := 3.0
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

@export_group("Dash")
@export var dash_boost := 600.0
@export var dash_duration := 0.14
@export var dash_cooldown := 0.15
@export var dash_buffer_time := 0.1
@export var max_air_dashes := 1
@export var dash_ignores_gravity := true

@export_group("Slide and Crouch")
@export var slide_min_speed := 900.0
@export var slide_friction := 0.0
@export var slide_slope_acceleration := 1000.0
@export var slide_end_speed := 250.0
@export_range(0.1, 1.0) var sliding_height_ratio := 0.35
@export var crawl_speed := 800.0

@export_group("Zipline")
@export var zipline_min_speed := 900.0
@export var zipline_max_speed := 2400.0
@export var zipline_gravity := 2400.0
@export var zipline_hang_distance := 80.0
@export var zipline_attach_time := 0.12
@export var zipline_jump_speed := 750.0
@export var zipline_regrab_delay := 0.35
@export var zipline_release_control_time := 0.15

@export_group("Wall Bounce")
@export var wall_bounce_enabled := true
@export var wall_bounce_min_speed := 700.0
@export var wall_bounce_energy_kept := 0.7
@export var wall_bounce_min_speed_out := 500.0
@export var wall_bounce_lift_ratio := 0.25
@export var wall_bounce_max_lift := 500.0
@export var wall_bounce_control_return_time := 0.3
@export var wall_bounce_cooldown := 0.12
@export var wall_bounce_refreshes_air_dash := true
@export var wall_bounce_hit_stop := 0.04

@export_group("Floor")
@export var floor_snap_distance := 60.0
@export var max_floor_angle_degrees := 47.0

@export_group("Combat")
@export var bounce_speed := 900.0
@export var bounce_speed_jump_held := 1250.0

@export_group("Juice")
@export var jump_stretch := Vector2(0.8, 1.25)
@export var dash_stretch := Vector2(1.5, 0.75)
@export var wall_squash := Vector2(0.55, 1.2)
@export var landing_squash_strength := 0.35
@export var landing_effect_min_speed := 450.0

@export var pose_tween_time := 0.1
@export_range(0.0, 1.0) var slope_tilt_strength := 0.7
@export var run_lean_angle := 0.1
@export var tilt_smoothing := 14.0
@export var run_dust_min_speed := 500.0
@export var art_faces_right := true
@export var fast_speed := 1600.0
@export var insane_speed := 2200.0
@export var afterimage_interval := 0.04
@export var afterimage_color := Color(0.5, 0.9, 1.0, 0.5)

const WALL_CHECK_DISTANCE := 2.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var effects_player: AnimationPlayer = $AnimationPlayer
@onready var camera: PlayerCamera = $Camera2D

@onready var feet_marker: Marker2D = $Markers/Feet
@onready var front_marker: Marker2D = $Markers/Front
@onready var back_marker: Marker2D = $Markers/Back
@onready var head_marker: Marker2D = $Markers/Head

@onready var run_dust: CPUParticles2D = $Markers/Feet/RunDust
@onready var slide_sparks: CPUParticles2D = $Markers/Feet/SlideSparks
@onready var land_dust: CPUParticles2D = $Markers/Feet/LandDust
@onready var jump_puff: CPUParticles2D = $Markers/Feet/JumpPuff
@onready var dash_trail: CPUParticles2D = $Markers/Back/DashTrail
@onready var zip_sparks: CPUParticles2D = $Markers/Head/ZipSparks
@onready var wall_burst: CPUParticles2D = $Particles/WallBurst

@onready var zipline: AudioStreamPlayer2D = $Audio/zipline
@onready var footstep: AudioStreamPlayer2D = $Audio/footstep


var state := State.NORMAL
var facing_direction := 1.0
var input_direction := 0.0
var current_run_speed := 0.0

var was_on_floor := false
var just_landed := false
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var launch_pending := false

var wall_bounce_cooldown_timer := 0.0
var dash_buffer_timer := 0.0
var one_shot_timer := 0.0
var afterimage_timer := 0.0
var speed_tier := SpeedTier.NORMAL

var zipline_start := Vector2.ZERO
var zipline_direction := Vector2.RIGHT
var zipline_length := 0.0
var zipline_progress := 0.0
var zipline_speed := 0.0
var zipline_regrab_timer := 0.0
var zipline_snap_offset := Vector2.ZERO
var zipline_tween: Tween

var control_strength := 1.0
var control_tween: Tween

var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var dash_direction := 1.0
var dash_current_speed := 0.0
var air_dashes_remaining := 0

var horizontal_speed_limit := 0.0
var jump_cut_enabled := true
var velocity_before_move := Vector2.ZERO

var body_shape: RectangleShape2D
var standing_height := 0.0
var shape_bottom_y := 0.0
var wall_check_result := KinematicCollision2D.new()

var visual_tween: Tween
var tilt_angle := 0.0
var recoil_angle := 0.0
var sprite_rest_x := 0.0
var marker_side_offset := 0.0


func _ready() -> void:
	DialFox.register_target("res://dialogue/speakers/Tofu.tres",sprite)
	body_shape = collision_shape.shape.duplicate() as RectangleShape2D
	collision_shape.shape = body_shape
	standing_height = body_shape.size.y
	shape_bottom_y = collision_shape.position.y + standing_height / 2.0

	sprite_rest_x = sprite.position.x
	marker_side_offset = absf(front_marker.position.x)

	current_run_speed = run_speed
	horizontal_speed_limit = max_horizontal_speed
	floor_snap_length = floor_snap_distance
	floor_max_angle = deg_to_rad(max_floor_angle_degrees)

	sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	update_timers(delta)
	update_floor_state()
	read_input()
	play_sfx()

	match state:
		State.NORMAL:
			process_normal_state(delta)
		State.DASHING:
			process_dash_state(delta)
		State.SLIDING:
			process_slide_state(delta)
		State.CROUCHING:
			process_crouch_state(delta)
		State.ZIPLINING:
			process_zipline_state(delta)

	update_slope_speed_setting()
	limit_horizontal_speed()

	velocity_before_move = velocity
	if state != State.ZIPLINING:
		move_and_slide()
		handle_wall_hit()

	update_visuals(delta)


func read_input() -> void:
	var left_held := Input.is_action_pressed("move_left")
	var right_held := Input.is_action_pressed("move_right")

	if left_held and right_held:
		if Input.is_action_just_pressed("move_left"):
			input_direction = -1.0
		elif Input.is_action_just_pressed("move_right"):
			input_direction = 1.0
	elif left_held:
		input_direction = -1.0
	elif right_held:
		input_direction = 1.0
	else:
		input_direction = 0.0

	if input_direction != 0.0:
		facing_direction = input_direction

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	if Input.is_action_just_pressed("dash"):
		dash_buffer_timer = dash_buffer_time


func update_timers(delta: float) -> void:
	coyote_timer = maxf(coyote_timer - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	wall_bounce_cooldown_timer = maxf(wall_bounce_cooldown_timer - delta, 0.0)
	dash_buffer_timer = maxf(dash_buffer_timer - delta, 0.0)
	zipline_regrab_timer = maxf(zipline_regrab_timer - delta, 0.0)
	one_shot_timer = maxf(one_shot_timer - delta, 0.0)

	horizontal_speed_limit = move_toward(horizontal_speed_limit, max_horizontal_speed, overspeed_limit_decay * delta)


func update_floor_state() -> void:
	var is_on_ground := is_on_floor() and not launch_pending
	launch_pending = false

	just_landed = is_on_ground and not was_on_floor
	was_on_floor = is_on_ground

	if just_landed:
		on_landed(velocity_before_move.y)

	if is_on_ground:
		coyote_timer = coyote_time
		if state != State.DASHING:
			air_dashes_remaining = max_air_dashes


func process_normal_state(delta: float) -> void:
	if try_start_dash():
		return
	if try_start_slide():
		return

	apply_gravity(delta)
	try_jump()
	update_sprint_speed(delta)
	apply_horizontal_movement(delta)


func update_sprint_speed(delta: float) -> void:
	if not is_on_floor():
		return

	var is_turning_around := velocity.x * input_direction < 0.0
	if input_direction == 0.0 or is_turning_around:
		current_run_speed = run_speed
	else:
		current_run_speed = minf(current_run_speed + sprint_build_rate * delta, max_run_speed)


func apply_horizontal_movement(delta: float) -> void:
	var is_on_ground := is_on_floor()

	if input_direction == 0.0:
		apply_friction(delta, is_on_ground)
		return

	var speed_toward_input := velocity.x * input_direction

	var acceleration: float
	if speed_toward_input < 0.0:
		acceleration = ground_turn_acceleration if is_on_ground else air_turn_acceleration
	elif speed_toward_input > current_run_speed:
		acceleration = ground_overspeed_deceleration if is_on_ground else air_overspeed_deceleration
	else:
		acceleration = ground_acceleration if is_on_ground else air_acceleration

	acceleration *= control_strength
	velocity.x = move_toward(velocity.x, input_direction * current_run_speed, acceleration * delta)


func apply_friction(delta: float, is_on_ground: bool) -> void:
	var friction := air_friction
	if is_on_ground:
		friction = ground_friction
	elif absf(velocity.x) > run_speed:
		friction = air_overspeed_deceleration

	velocity.x = move_toward(velocity.x, 0.0, friction * control_strength * delta)


func apply_gravity(delta: float) -> void:
	var gravity := rise_gravity

	if velocity.y > 0.0:
		gravity = fall_gravity
		jump_cut_enabled = true
	elif jump_cut_enabled and not Input.is_action_pressed("jump"):
		gravity = rise_gravity * jump_release_gravity_multiplier

	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)


func limit_horizontal_speed() -> void:
	velocity.x = clampf(velocity.x, -horizontal_speed_limit, horizontal_speed_limit)


func update_slope_speed_setting() -> void:
	if not is_on_floor() or get_floor_angle() == 0.0:
		return

	var is_going_downhill := velocity.x * get_floor_normal().x > 0.0
	floor_constant_speed = not is_going_downhill


func try_jump() -> void:
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		jump_from_ground()


func jump_from_ground() -> void:
	velocity.y = -jump_speed
	jump_cut_enabled = true
	jump_buffer_timer = 0.0
	coyote_timer = 0.0

	play_squash(jump_stretch, 0.3)
	jump_puff.restart()
	jumped.emit()


func try_start_dash() -> bool:
	if dash_buffer_timer <= 0.0:
		return false
	if dash_cooldown_timer > 0.0:
		return false

	var is_air_dash := not is_on_floor()
	if is_air_dash and air_dashes_remaining <= 0:
		return false

	var direction := input_direction if input_direction != 0.0 else facing_direction

	if is_touching_wall(direction):
		return false

	if state == State.SLIDING or state == State.CROUCHING:
		if not can_stand_up():
			return false
		stand_up()

	dash_buffer_timer = 0.0
	if is_air_dash:
		air_dashes_remaining -= 1

	var speed_in_dash_direction := maxf(velocity.x * direction, run_speed)

	change_state(State.DASHING)
	dash_direction = direction
	facing_direction = direction
	dash_timer = dash_duration
	dash_current_speed = minf(speed_in_dash_direction + dash_boost, absolute_max_speed)
	horizontal_speed_limit = maxf(horizontal_speed_limit, dash_current_speed)
	velocity.x = dash_direction * dash_current_speed
	if dash_ignores_gravity:
		velocity.y = 0.0

	play_squash(dash_stretch, 0.25)
	spawn_afterimage()
	camera.kick(Vector2(dash_direction, 0.0), 40.0)
	dashed.emit(dash_direction)
	return true


func process_dash_state(delta: float) -> void:
	dash_timer -= delta

	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		finish_dash()
		jump_from_ground()
		return

	if is_on_floor() and Input.is_action_just_pressed("slide"):
		finish_dash()
		try_start_slide()
		return

	velocity.x = dash_direction * dash_current_speed
	if dash_ignores_gravity:
		velocity.y = 0.0
	else:
		apply_gravity(delta)

	if dash_timer <= 0.0:
		finish_dash()


func finish_dash() -> void:
	change_state(State.NORMAL)
	dash_cooldown_timer = dash_cooldown
	velocity.x = dash_direction * dash_current_speed


func try_start_slide() -> bool:
	if not is_on_floor():
		return false

	var wants_to_slide := Input.is_action_just_pressed("slide") \
			or (just_landed and Input.is_action_pressed("slide"))
	if not wants_to_slide:
		return false

	var direction := input_direction if input_direction != 0.0 else signf(velocity.x)
	var is_moving_fast := absf(velocity.x) >= crawl_speed

	if direction == 0.0 or (input_direction == 0.0 and not is_moving_fast):
		start_crouch()
		return true

	var starting_speed := slide_min_speed
	if signf(velocity.x) == direction:
		starting_speed = maxf(absf(velocity.x), slide_min_speed)

	begin_slide(direction, starting_speed)
	return true


func begin_slide(direction: float, speed: float) -> void:
	change_state(State.SLIDING)
	facing_direction = direction
	velocity.x = direction * speed
	set_body_height(standing_height * sliding_height_ratio)
	slide_started.emit()


func start_crouch() -> void:
	change_state(State.CROUCHING)
	set_body_height(standing_height * sliding_height_ratio)


func process_slide_state(delta: float) -> void:
	if try_start_dash():
		return

	apply_gravity(delta)

	if is_on_floor():
		velocity.x += get_floor_normal().x * slide_slope_acceleration * delta
	velocity.x = move_toward(velocity.x, 0.0, slide_friction * delta)

	var has_headroom := can_stand_up()
	if has_headroom and jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		stand_up()
		jump_from_ground()
		return

	if not has_headroom:
		crawl_under_ceiling(delta)

	var slide_is_over := not is_on_floor() \
			or not Input.is_action_pressed("slide") \
			or absf(velocity.x) <= slide_end_speed
	if slide_is_over:
		end_slide()


func crawl_under_ceiling(delta: float) -> void:
	if input_direction == 0.0:
		return

	var speed_toward_input := velocity.x * input_direction
	if speed_toward_input < crawl_speed:
		velocity.x = move_toward(velocity.x, input_direction * crawl_speed, ground_turn_acceleration * delta)


func end_slide() -> void:
	if can_stand_up():
		stand_up()
	else:
		change_state(State.CROUCHING)


func process_crouch_state(delta: float) -> void:
	if try_start_dash():
		return

	apply_gravity(delta)

	var has_headroom := can_stand_up()
	if has_headroom and jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		stand_up()
		jump_from_ground()
		return

	if has_headroom and (not is_on_floor() or not Input.is_action_pressed("slide")):
		stand_up()
		return

	move_while_crouched(delta)


func move_while_crouched(delta: float) -> void:
	if input_direction == 0.0:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * control_strength * delta)
		return

	var acceleration := ground_acceleration
	if velocity.x * input_direction < 0.0:
		acceleration = ground_turn_acceleration
	elif velocity.x * input_direction > crawl_speed:
		acceleration = ground_overspeed_deceleration

	velocity.x = move_toward(velocity.x, input_direction * crawl_speed, acceleration * control_strength * delta)


func stand_up() -> void:
	change_state(State.NORMAL)
	set_body_height(standing_height)


func can_stand_up() -> bool:
	var missing_height := standing_height - body_shape.size.y
	return not test_move(global_transform, Vector2(0.0, -missing_height))


func set_body_height(new_height: float) -> void:
	body_shape.size.y = new_height
	collision_shape.position.y = shape_bottom_y - new_height / 2.0


func try_grab_zipline(line_start: Vector2, line_end: Vector2) -> bool:
	if state == State.ZIPLINING or zipline_regrab_timer > 0.0:
		return false
	if state == State.SLIDING or state == State.CROUCHING:
		return false

	var line := line_end - line_start
	if line.length() < 1.0:
		return false

	if state == State.DASHING:
		finish_dash()

	zipline_start = line_start
	zipline_length = line.length()
	zipline_direction = line / zipline_length

	var hand_position := global_position + Vector2(0.0, -standing_height)
	zipline_progress = clampf((hand_position - line_start).dot(zipline_direction), 0.0, zipline_length)

	var entry_speed := velocity.dot(zipline_direction)
	var travel_sign := signf(entry_speed)
	if absf(entry_speed) < 300.0:
		if absf(zipline_direction.y) > 0.01:
			travel_sign = signf(zipline_direction.y)
		else:
			travel_sign = facing_direction * signf(zipline_direction.x)
	zipline_speed = travel_sign * clampf(absf(entry_speed), zipline_min_speed, zipline_max_speed)

	var hanging_position := zipline_hanging_position()
	zipline_snap_offset = (global_position - hanging_position).limit_length(160.0)
	if zipline_tween:
		zipline_tween.kill()
	zipline_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	zipline_tween.tween_property(self, "zipline_snap_offset", Vector2.ZERO, zipline_attach_time)

	change_state(State.ZIPLINING)
	velocity = zipline_direction * zipline_speed
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	refresh_air_dash()

	play_squash(Vector2(0.85, 1.2), 0.25)
	play_effect(&"flash")
	camera.shake(4.0)
	camera.kick(zipline_direction * signf(zipline_speed), 25.0)
	zipline_grabbed.emit()
	return true


func zipline_hanging_position() -> Vector2:
	var point_on_line := zipline_start + zipline_direction * clampf(zipline_progress, 0.0, zipline_length)
	return point_on_line + Vector2(0.0, zipline_hang_distance)


func process_zipline_state(delta: float) -> void:
	zipline_speed += zipline_direction.y * zipline_gravity * delta
	zipline_speed = signf(zipline_speed) * clampf(absf(zipline_speed), zipline_min_speed, zipline_max_speed)
	

	zipline_progress += zipline_speed * delta
	velocity = zipline_direction * zipline_speed
	if absf(velocity.x) > 1.0:
		facing_direction = signf(velocity.x)

	if jump_buffer_timer > 0.0:
		jump_buffer_timer = 0.0
		release_zipline(true)
		return
	if dash_buffer_timer > 0.0:
		release_zipline(false)
		try_start_dash()
		return
	if Input.is_action_just_pressed("slide"):
		release_zipline(false)
		return

	if zipline_progress <= 0.0 or zipline_progress >= zipline_length:
		zipline_progress = clampf(zipline_progress, 0.0, zipline_length)
		release_zipline(false)
		return

	global_position = zipline_hanging_position() + zipline_snap_offset


func release_zipline(is_jumping: bool) -> void:
	if state != State.ZIPLINING:
		return

	if zipline_tween:
		zipline_tween.kill()
	zipline_snap_offset = Vector2.ZERO
	change_state(State.NORMAL)

	velocity = zipline_direction * zipline_speed
	if is_jumping:
		velocity.y = minf(velocity.y, -zipline_jump_speed)
		jump_cut_enabled = true
		play_squash(jump_stretch, 0.3)
		jumped.emit()
	else:
		jump_cut_enabled = false

	horizontal_speed_limit = maxf(horizontal_speed_limit, minf(absf(velocity.x), absolute_max_speed))
	zipline_regrab_timer = zipline_regrab_delay
	coyote_timer = 0.0
	launch_pending = true
	lose_control(zipline_release_control_time)
	zipline_released.emit()


func handle_wall_hit() -> void:
	if not is_on_wall():
		return

	var wall_normal := get_wall_normal()
	var speed_into_wall := -velocity_before_move.x * signf(wall_normal.x)

	var can_bounce := wall_bounce_enabled \
			and wall_bounce_cooldown_timer <= 0.0 \
			and speed_into_wall >= wall_bounce_min_speed
	if can_bounce:
		bounce_off_wall(signf(wall_normal.x), speed_into_wall)
	elif state == State.DASHING and speed_into_wall > 0.0:
		finish_dash()
		velocity.x = 0.0


func bounce_off_wall(direction_away: float, impact_speed: float) -> void:
	wall_burst.global_position = global_position + Vector2(-direction_away * body_shape.size.x / 2.0, -standing_height / 2.0)

	if state == State.DASHING:
		finish_dash()

	var rebound_speed := maxf(impact_speed * wall_bounce_energy_kept, wall_bounce_min_speed_out)
	velocity.x = direction_away * rebound_speed
	horizontal_speed_limit = maxf(horizontal_speed_limit, minf(rebound_speed, absolute_max_speed))
	facing_direction = direction_away

	if state != State.SLIDING and state != State.CROUCHING:
		var lift := minf(impact_speed * wall_bounce_lift_ratio, wall_bounce_max_lift)
		velocity.y = minf(velocity.y, -lift)
		jump_cut_enabled = false
		coyote_timer = 0.0
		launch_pending = true

	if wall_bounce_refreshes_air_dash:
		refresh_air_dash()

	wall_bounce_cooldown_timer = wall_bounce_cooldown
	lose_control(wall_bounce_control_return_time)
	play_wall_bounce_effects(direction_away, impact_speed)
	wall_bounced.emit(impact_speed, direction_away)


func play_wall_bounce_effects(direction_away: float, impact_speed: float) -> void:
	var strength := clampf(inverse_lerp(wall_bounce_min_speed, max_horizontal_speed, impact_speed), 0.0, 1.0)

	play_squash(wall_squash, 0.4, -direction_away * 0.25, Tween.TRANS_BACK)

	camera.shake(4.0 + 14.0 * strength)
	camera.kick(Vector2(-direction_away, 0.0), 30.0 + 50.0 * strength, 0.35)
	camera.punch_zoom(0.04 + 0.06 * strength)

	wall_burst.amount = 8 + int(24.0 * strength)
	wall_burst.direction = Vector2(direction_away, -0.4)
	wall_burst.restart()

	play_one_shot(&"wall_bounce")
	play_effect(&"flash")
	hit_stop(wall_bounce_hit_stop * (0.5 + strength))


func hit_stop(duration: float) -> void:
	if duration <= 0.0 or Engine.time_scale < 1.0:
		return

	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func lose_control(return_time: float) -> void:
	if control_tween:
		control_tween.kill()
	if return_time <= 0.0:
		control_strength = 1.0
		return

	control_strength = 0.0
	control_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	control_tween.tween_property(self, "control_strength", 1.0, return_time)


func is_touching_wall(direction: float) -> bool:
	var sideways_motion := Vector2(direction * WALL_CHECK_DISTANCE, 0.0)
	if not test_move(global_transform, sideways_motion, wall_check_result):
		return false

	return absf(wall_check_result.get_normal().x) > 0.9


func add_impulse(impulse: Vector2, control_return_time := 0.15) -> void:
	if state == State.DASHING:
		finish_dash()

	velocity += impulse
	lose_control(control_return_time)

	var wanted_limit := minf(absf(velocity.x), absolute_max_speed)
	horizontal_speed_limit = maxf(horizontal_speed_limit, wanted_limit)

	if impulse.y < 0.0:
		jump_cut_enabled = false
		coyote_timer = 0.0
		launch_pending = true


func launch(new_velocity: Vector2, control_return_time := 0.15) -> void:
	add_impulse(new_velocity - velocity, control_return_time)


func bounce_off_enemy() -> void:
	if state == State.DASHING:
		finish_dash()

	var speed := bounce_speed
	if Input.is_action_pressed("jump"):
		speed = bounce_speed_jump_held

	velocity.y = minf(velocity.y, -speed)
	jump_cut_enabled = false
	coyote_timer = 0.0
	launch_pending = true
	refresh_air_dash()

	play_squash(jump_stretch, 0.3)
	jump_puff.restart()


func refresh_air_dash() -> void:
	air_dashes_remaining = max_air_dashes
	dash_cooldown_timer = 0.0


func teleport_to(new_position: Vector2) -> void:
	global_position = new_position
	velocity = Vector2.ZERO
	reset_physics_interpolation()
	camera.snap_to_target()


func change_state(new_state: State) -> void:
	if new_state == state:
		return

	var old_state := state
	state = new_state

	if rest_scale_for(old_state) != rest_scale_for(new_state):
		tween_to_rest_pose()

	state_changed.emit(old_state, new_state)


func rest_scale_for(for_state: State) -> Vector2:

	return Vector2.ONE


func on_landed(impact_speed: float) -> void:
	landed.emit(impact_speed)
	if impact_speed < landing_effect_min_speed:
		return

	var impact := clampf(impact_speed / max_fall_speed, 0.0, 1.0)
	var squash := Vector2(1.0 + landing_squash_strength * impact, 1.0 - landing_squash_strength * 0.7 * impact)
	play_squash(squash, 0.35)

	land_dust.amount = 6 + int(14.0 * impact)
	land_dust.restart()
	camera.shake(8.0 * impact)
	play_one_shot(&"land")


func play_squash(squash: Vector2, duration: float, lean_angle := 0.0, trans := Tween.TRANS_QUART) -> void:
	if visual_tween:
		visual_tween.kill()

	var rest_scale := rest_scale_for(state)
	visual.scale = rest_scale * squash
	recoil_angle = lean_angle

	visual_tween = create_tween().set_parallel(true).set_trans(trans).set_ease(Tween.EASE_OUT)
	visual_tween.tween_property(visual, "scale", rest_scale, duration)
	visual_tween.tween_property(self, "recoil_angle", 0.0, duration)


func tween_to_rest_pose() -> void:
	if visual_tween:
		visual_tween.kill()

	visual_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	visual_tween.tween_property(visual, "scale", rest_scale_for(state), pose_tween_time)
	visual_tween.tween_property(self, "recoil_angle", 0.0, pose_tween_time)


func update_visuals(delta: float) -> void:
	update_facing_visuals()
	update_tilt(delta)
	update_particles()
	update_speed_tier()
	update_afterimages(delta)
	update_animation()


func update_facing_visuals() -> void:
	var side := facing_direction if art_faces_right else -facing_direction
	sprite.flip_h = side < 0.0
	sprite.position.x = sprite_rest_x * side

	front_marker.position.x = marker_side_offset * facing_direction
	back_marker.position.x = -marker_side_offset * facing_direction


func update_tilt(delta: float) -> void:
	var target_tilt := 0.0
	if state == State.ZIPLINING:
		target_tilt = facing_direction * 0.2
	elif is_on_floor():
		var floor_normal := get_floor_normal()
		target_tilt = atan2(floor_normal.x, -floor_normal.y) * slope_tilt_strength
		if state == State.NORMAL:
			var speed_ratio := clampf(absf(velocity.x) / max_horizontal_speed, 0.0, 1.0)
			target_tilt += facing_direction * speed_ratio * run_lean_angle

	tilt_angle = lerpf(tilt_angle, target_tilt, 1.0 - exp(-tilt_smoothing * delta))
	visual.rotation = tilt_angle + recoil_angle


func update_particles() -> void:
	var speed := absf(velocity.x)
	var on_ground := is_on_floor()

	run_dust.direction = Vector2(-facing_direction, -0.35)
	set_emitting(run_dust, on_ground and state == State.NORMAL and speed > run_dust_min_speed)

	slide_sparks.direction = Vector2(-signf(velocity.x), -0.5)
	set_emitting(slide_sparks, on_ground and state == State.SLIDING and speed > slide_end_speed)

	dash_trail.direction = Vector2(-dash_direction, 0.0)
	set_emitting(dash_trail, state == State.DASHING)

	zip_sparks.direction = -velocity.normalized()
	set_emitting(zip_sparks, state == State.ZIPLINING)


func set_emitting(particles: CPUParticles2D, should_emit: bool) -> void:
	if particles.emitting != should_emit:
		particles.emitting = should_emit


func update_speed_tier() -> void:
	var speed := absf(velocity.x)
	var new_tier := tier_for_speed(speed)

	if new_tier < speed_tier and tier_for_speed(speed + 150.0) >= speed_tier:
		return

	if new_tier != speed_tier:
		speed_tier = new_tier
		speed_tier_changed.emit(speed_tier)


func tier_for_speed(speed: float) -> SpeedTier:
	if speed >= insane_speed:
		return SpeedTier.INSANE
	if speed >= fast_speed:
		return SpeedTier.FAST
	return SpeedTier.NORMAL


func update_afterimages(delta: float) -> void:
	if state != State.DASHING and speed_tier != SpeedTier.INSANE:
		afterimage_timer = 0.0
		return

	afterimage_timer -= delta
	if afterimage_timer <= 0.0:
		afterimage_timer = afterimage_interval
		spawn_afterimage()


func spawn_afterimage() -> void:
	var frame_texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if frame_texture == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = frame_texture
	ghost.centered = sprite.centered
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.modulate = afterimage_color
	ghost.z_index = -1
	get_parent().add_child(ghost)
	ghost.global_transform = sprite.global_transform
	ghost.reset_physics_interpolation()

	var fade := ghost.create_tween()
	fade.tween_property(ghost, "modulate:a", 0.0, 0.3)
	fade.tween_callback(ghost.queue_free)


func update_animation() -> void:
	if one_shot_timer > 0.0:
		return

	if state == State.NORMAL and is_on_floor():
		sprite.speed_scale = clampf(absf(velocity.x) / run_speed, 0.8, 2.0)
	else:
		sprite.speed_scale = 1.0

	play_animation(choose_animation())


func choose_animation() -> StringName:
	match state:
		State.DASHING:
			return &"dash"
		State.SLIDING:
			return &"slide"
		State.CROUCHING:
			return &"crouch_walk" if absf(velocity.x) > 20.0 else &"crouch"
		State.ZIPLINING:
			return &"zipline"

	if is_on_floor():
		return &"run" if absf(velocity.x) > 20.0 else &"idle"
	return &"jump" if velocity.y < 0.0 else &"fall"


func play_animation(animation_name: StringName, restart := false) -> void:
	if not sprite.sprite_frames.has_animation(animation_name):
		return
	if sprite.animation == animation_name and not restart:
		return

	sprite.play(animation_name)
	if restart:
		sprite.frame = 0
		sprite.frame_progress = 0.0


func play_one_shot(animation_name: StringName) -> void:
	if not sprite.sprite_frames.has_animation(animation_name):
		return

	play_animation(animation_name, true)
	var frames_per_second := maxf(sprite.sprite_frames.get_animation_speed(animation_name), 0.01)
	var length := sprite.sprite_frames.get_frame_count(animation_name) / frames_per_second
	one_shot_timer = length / maxf(sprite.speed_scale, 0.01)


func play_effect(effect_name: StringName) -> void:
	if not effects_player.has_animation(effect_name):
		return
	effects_player.stop()
	effects_player.play(effect_name)


func play_sfx():
	if state == State.ZIPLINING:
		if zipline.playing:
			return
		else:
			zipline.play()
	else:
		zipline.stop()
