
extends CharacterBody2D

signal state_changed(old_state, new_state)
signal jumped
signal landed(impact_speed: float)
signal slide_started
signal zipline_grabbed
signal zipline_released
signal speed_tier_changed(tier)
signal wall_bounced(impact_speed: float, direction: float)

enum State {
	NORMAL,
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
@export var ground_acceleration := 3800.0
@export var ground_turn_acceleration := 6500.0
@export var ground_friction := 3200.0

@export_group("Air Control")
@export var air_acceleration := 2600.0
@export var air_turn_acceleration := 4200.0
@export var air_friction := 220.0

@export_group("Momentum")
@export var ground_overspeed_deceleration := 1000.0
@export var air_overspeed_deceleration := 120.0
@export var max_horizontal_speed := 2600.0
@export var absolute_max_speed := 4500.0
@export var overspeed_limit_decay := 1200.0

@export_group("Jumping")
@export var jump_speed := 700.0
@export var rise_gravity := 2100.0
@export var fall_gravity := 3000.0
@export var max_fall_speed := 1800.0
@export var jump_release_gravity_multiplier := 3.0
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

@export_group("Slide and Crouch")
@export var slide_min_speed := 900.0
@export var slide_friction := 0.0
@export var slide_slope_acceleration := 1100.0
@export var slide_steering := 750.0
@export var slide_turn_acceleration := 5000.0
@export var slide_end_speed := 250.0
@export_range(0.1, 1.0) var sliding_height_ratio := 0.35
@export var crawl_speed := 800.0

@export_group("Zipline")
@export var zipline_min_speed := 800.0
@export var zipline_max_speed := 2800.0
@export var zipline_gravity := 2200.0
@export var zipline_drag := 24.0
@export var zipline_pump_acceleration := 500.0
@export var zipline_brake_acceleration := 1100.0
@export var zipline_hang_distance := 78.0
@export var zipline_attach_time := 0.1
@export var zipline_jump_speed := 850.0
@export var zipline_end_launch_lift := 520.0
@export var zipline_end_tangent_boost := 180.0
@export var zipline_regrab_delay := 0.3

@export_group("Wall Bounce")
@export var wall_bounce_enabled := true
@export var wall_bounce_min_speed := 1700.0
@export var wall_bounce_energy_kept := 0.75
@export var wall_bounce_min_speed_out := 500.0
@export var wall_bounce_lift_ratio := 0.25
@export var wall_bounce_max_lift := 480.0
@export_range(0.0, 25.0, 0.5) var wall_normal_tolerance_degrees := 10.0
@export var wall_bounce_cooldown := 0.16
@export var wall_bounce_hit_stop := 0.025

@export_group("Floor")
@export var floor_snap_distance := 32.0
@export var slide_floor_snap_distance := 56.0
@export var max_floor_angle_degrees := 47.0

@export_group("Combat")
@export var bounce_speed := 900.0
@export var bounce_speed_jump_held := 1250.0

@export_group("Juice")
@export var jump_stretch := Vector2(0.8, 1.25)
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
@export var afterimage_interval := 0.06
@export_range(1, 32) var max_active_afterimages := 10
@export var afterimage_color := Color(0.5, 0.9, 1.0, 0.5)

const AFTERIMAGE_SCENE := preload("res://Scenes/entities/afterimage.tscn")
const RELEASE_BURST_SCENE := preload("res://Scenes/entities/punch_impact.tscn")

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var effects_player: AnimationPlayer = $AnimationPlayer
@onready var camera: PlayerCamera = $Camera2D
@onready var zipline_grip: Line2D = $ZiplineGrip

@onready var feet_marker: Marker2D = $Markers/Feet
@onready var front_marker: Marker2D = $Markers/Front
@onready var back_marker: Marker2D = $Markers/Back
@onready var head_marker: Marker2D = $Markers/Head

@onready var run_dust: CPUParticles2D = $Markers/Feet/RunDust
@onready var slide_sparks: CPUParticles2D = $Markers/Feet/SlideSparks
@onready var land_dust: CPUParticles2D = $Markers/Feet/LandDust
@onready var jump_puff: CPUParticles2D = $Markers/Feet/JumpPuff
@onready var zip_sparks: CPUParticles2D = $Markers/Head/ZipSparks
@onready var wall_burst: CPUParticles2D = $Particles/WallBurst
@onready var punch_controller: PunchController = $PunchController
@onready var punch_sprite: Sprite2D = $PunchController/Fist/Sprite2D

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
var active_zipline: Zipline

var control_strength := 1.0
var control_tween: Tween

var active_afterimages: Array[Afterimage] = []

var horizontal_speed_limit := 0.0
var jump_cut_enabled := true
var velocity_before_move := Vector2.ZERO

var body_shape: RectangleShape2D
var standing_height := 0.0
var shape_bottom_y := 0.0

var visual_tween: Tween
var tilt_angle := 0.0
var recoil_angle := 0.0
var sprite_rest_x := 0.0
var marker_side_offset := 0.0
var slide_anim_pos := Vector2(-24, -24)
var normal_anim_pos := Vector2(0.994, -34.83)


func _ready() -> void:
	DialFox.register_target("res://dialogue/speakers/Tofu.tres", sprite)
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

	match state:
		State.NORMAL:
			process_normal_state(delta)
		State.SLIDING:
			process_slide_state(delta)
		State.CROUCHING:
			process_crouch_state(delta)
		State.ZIPLINING:
			process_zipline_state(delta)

	update_slope_speed_setting()
	limit_horizontal_speed()

	velocity_before_move = velocity
	floor_snap_length = slide_floor_snap_distance if state == State.SLIDING else floor_snap_distance

	if state != State.ZIPLINING:
		move_and_slide()
		handle_wall_hit()

	check_hazards()
	update_visuals(delta)


func check_hazards() -> void:
	for tilemap in get_tree().get_nodes_in_group("hazard_tilemaps"):
		if not tilemap is TileMapLayer:
			continue

		var tile_position = tilemap.local_to_map(
			tilemap.to_local(global_position)
		)

		var tile_data = tilemap.get_cell_tile_data(tile_position)

		if tile_data != null and tile_data.get_custom_data("hazard") == true:
			var manager := LevelUtils.get_manager(get_tree())
			if manager:
				manager.kill_player()
			return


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


func update_timers(delta: float) -> void:
	coyote_timer = maxf(coyote_timer - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	wall_bounce_cooldown_timer = maxf(wall_bounce_cooldown_timer - delta, 0.0)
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


func process_normal_state(delta: float) -> void:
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
	var speed := absf(velocity.x)
	var friction := air_friction

	if is_on_ground:
		friction = ground_friction
		if speed > current_run_speed:
			friction = ground_overspeed_deceleration
	elif speed > run_speed:
		friction = air_overspeed_deceleration

	velocity.x = move_toward(velocity.x, 0.0, friction * control_strength * delta)


func apply_gravity(delta: float) -> void:
	var gravity := rise_gravity
	var fall_limit := max_fall_speed

	if is_instance_valid(punch_controller) and punch_controller.is_slam_active():
		fall_limit = punch_controller.slam_max_speed

	if velocity.y > 0.0:
		gravity = fall_gravity
		jump_cut_enabled = true
	elif jump_cut_enabled and not Input.is_action_pressed("jump"):
		gravity = rise_gravity * jump_release_gravity_multiplier

	velocity.y = minf(velocity.y + gravity * delta, fall_limit)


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


func try_start_slide() -> bool:
	if not is_on_floor():
		return false

	var wants_to_slide := Input.is_action_just_pressed("slide") \
			or (just_landed and Input.is_action_pressed("slide"))
	if not wants_to_slide:
		return false

	var is_moving_fast := absf(velocity.x) >= crawl_speed
	var direction := signf(velocity.x) if is_moving_fast else input_direction

	if direction == 0.0:
		start_crouch()
		return true

	var starting_speed := slide_min_speed
	if signf(velocity.x) == direction:
		starting_speed = maxf(absf(velocity.x), slide_min_speed)

	begin_slide(direction, starting_speed)
	return true


func begin_slide(direction: float, speed: float) -> void:
	change_state(State.SLIDING)
	sprite.position.y = slide_anim_pos.y
	facing_direction = direction
	velocity.x = direction * speed
	set_body_height(standing_height * sliding_height_ratio)
	slide_started.emit()


func start_crouch() -> void:
	change_state(State.CROUCHING)
	set_body_height(standing_height * sliding_height_ratio)


func process_slide_state(delta: float) -> void:
	apply_gravity(delta)

	if is_on_floor():
		velocity.x += get_floor_normal().x * slide_slope_acceleration * delta

	if input_direction != 0.0:
		if velocity.x * input_direction < 0.0:
			velocity.x = move_toward(velocity.x, input_direction * slide_min_speed, slide_turn_acceleration * delta)
		else:
			velocity.x += input_direction * slide_steering * delta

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
	sprite.position.y = normal_anim_pos.y
	if can_stand_up():
		stand_up()
	else:
		change_state(State.CROUCHING)


func process_crouch_state(delta: float) -> void:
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
	sprite.position.y = normal_anim_pos.y
	change_state(State.NORMAL)
	set_body_height(standing_height)


func can_stand_up() -> bool:
	var missing_height := standing_height - body_shape.size.y
	if missing_height <= 0.1:
		return true
	return not test_move(global_transform, Vector2(0.0, -missing_height))


func set_body_height(new_height: float) -> void:
	body_shape.size.y = new_height
	collision_shape.position.y = shape_bottom_y - new_height / 2.0


func try_grab_zipline(line_start: Vector2, line_end: Vector2, zipline: Zipline = null) -> bool:
	if state == State.ZIPLINING or zipline_regrab_timer > 0.0:
		return false
	if state == State.SLIDING or state == State.CROUCHING:
		return false

	var line := line_end - line_start
	if line.length() < 1.0:
		return false

	active_zipline = zipline
	zipline_start = line_start
	zipline_length = line.length()
	zipline_direction = line / zipline_length

	var hand_position := global_position + Vector2(0.0, -standing_height)
	zipline_progress = clampf((hand_position - line_start).dot(zipline_direction), 0.0, zipline_length)

	var entry_speed := velocity.dot(zipline_direction)
	var travel_sign := signf(entry_speed)
	if absf(entry_speed) < 300.0:
		if absf(zipline_direction.y) > 0.05:
			travel_sign = signf(zipline_direction.y)
		else:
			travel_sign = facing_direction * signf(zipline_direction.x)

	zipline_speed = travel_sign * clampf(absf(entry_speed), zipline_min_speed, zipline_max_speed)
	update_zipline_cable()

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
	refill_punches()

	play_squash(Vector2(0.85, 1.2), 0.25)
	play_effect(&"flash")
	camera.shake(4.0)
	camera.kick(zipline_direction * signf(zipline_speed), 32.0)
	camera.punch_zoom(0.035)
	zipline_grabbed.emit()
	return true


func zipline_hanging_position() -> Vector2:
	if is_instance_valid(active_zipline):
		return active_zipline.get_rider_position(zipline_progress / maxf(zipline_length, 1.0), zipline_hang_distance)

	var point_on_line := zipline_start + zipline_direction * clampf(zipline_progress, 0.0, zipline_length)
	return point_on_line + Vector2.DOWN * zipline_hang_distance


func update_zipline_cable() -> void:
	if is_instance_valid(active_zipline):
		active_zipline.set_rider(zipline_progress / maxf(zipline_length, 1.0))


func process_zipline_state(delta: float) -> void:
	zipline_speed += zipline_direction.y * zipline_gravity * delta

	if input_direction != 0.0 and absf(zipline_direction.x) > 0.15:
		var input_along_cable := input_direction * signf(zipline_direction.x)
		if zipline_speed == 0.0 or signf(zipline_speed) == input_along_cable:
			zipline_speed += input_along_cable * zipline_pump_acceleration * delta
		else:
			zipline_speed = move_toward(zipline_speed, 0.0, zipline_brake_acceleration * delta)

	zipline_speed = move_toward(zipline_speed, 0.0, zipline_drag * delta)
	zipline_speed = clampf(zipline_speed, -zipline_max_speed, zipline_max_speed)
	zipline_progress += zipline_speed * delta
	velocity = zipline_direction * zipline_speed

	if absf(velocity.x) > 1.0:
		facing_direction = signf(velocity.x)

	update_zipline_cable()

	if jump_buffer_timer > 0.0:
		jump_buffer_timer = 0.0
		release_zipline(true)
		return

	if Input.is_action_just_pressed("slide"):
		release_zipline(false)
		return

	if zipline_progress <= 0.0 or zipline_progress >= zipline_length:
		zipline_progress = clampf(zipline_progress, 0.0, zipline_length)
		update_zipline_cable()
		global_position = zipline_hanging_position() + zipline_snap_offset
		release_zipline(false, true)
		return

	global_position = zipline_hanging_position() + zipline_snap_offset


func release_zipline(is_jumping: bool, at_endpoint := false) -> void:
	if state != State.ZIPLINING:
		return

	var release_direction := zipline_direction * signf(zipline_speed)
	var release_strength := clampf(absf(zipline_speed) / zipline_max_speed, 0.0, 1.0)

	if zipline_tween:
		zipline_tween.kill()
	zipline_snap_offset = Vector2.ZERO
	if is_instance_valid(active_zipline):
		active_zipline.clear_rider()
	active_zipline = null

	change_state(State.NORMAL)
	velocity = zipline_direction * zipline_speed

	if is_jumping:
		velocity.y = minf(velocity.y, -zipline_jump_speed)
		jump_cut_enabled = true
		play_squash(jump_stretch, 0.3)
		jumped.emit()
	elif at_endpoint:
		var launch_strength := maxf(release_strength, 0.35)
		velocity += release_direction * zipline_end_tangent_boost * launch_strength
		velocity.y = minf(velocity.y, -zipline_end_launch_lift * launch_strength)
		play_squash(Vector2(1.2, 0.85), 0.2)
	else:
		play_squash(Vector2(1.12, 0.9), 0.16)

	horizontal_speed_limit = maxf(horizontal_speed_limit, minf(absf(velocity.x), absolute_max_speed))
	zipline_regrab_timer = zipline_regrab_delay
	coyote_timer = 0.0
	launch_pending = true

	camera.kick(release_direction, 48.0 + 34.0 * release_strength, 0.28)
	camera.shake(2.0 + 5.0 * release_strength)
	camera.punch_zoom(0.045 + 0.035 * release_strength)

	var burst := RELEASE_BURST_SCENE.instantiate() as Node2D
	get_parent().add_child(burst)
	burst.global_position = global_position + Vector2(0.0, -zipline_hang_distance)
	burst.scale = Vector2.ONE * (0.5 + 0.5 * release_strength)
	zipline_released.emit()


func handle_wall_hit() -> void:
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		var normal := collision.get_normal()

		if not is_vertical_wall(normal):
			continue

		var impact_speed := -velocity_before_move.dot(normal)
		if impact_speed <= 0.0:
			continue

		var can_bounce := wall_bounce_enabled \
				and wall_bounce_cooldown_timer <= 0.0 \
				and impact_speed >= wall_bounce_min_speed
		if can_bounce:
			bounce_off_wall(signf(normal.x), impact_speed)
			return

		return


func is_vertical_wall(normal: Vector2) -> bool:
	var allowed_normal_y := sin(deg_to_rad(wall_normal_tolerance_degrees))
	return absf(normal.y) <= allowed_normal_y


func bounce_off_wall(direction_away: float, impact_speed: float) -> void:
	wall_burst.global_position = global_position + Vector2(-direction_away * body_shape.size.x / 2.0, -standing_height / 2.0)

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

	wall_bounce_cooldown_timer = wall_bounce_cooldown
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
	var timer := get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)


func lose_control(return_time: float) -> void:
	if control_tween:
		control_tween.kill()
	if return_time <= 0.0:
		control_strength = 1.0
		return

	control_strength = 0.0
	control_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	control_tween.tween_property(self, "control_strength", 1.0, return_time)


func add_impulse(impulse: Vector2, control_return_time := 0.0) -> void:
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
	var speed := bounce_speed
	if Input.is_action_pressed("jump"):
		speed = bounce_speed_jump_held

	velocity.y = minf(velocity.y, -speed)
	jump_cut_enabled = false
	coyote_timer = 0.0
	launch_pending = true
	refill_punches()
	refresh_punch()

	play_squash(jump_stretch, 0.3)
	jump_puff.restart()


func refill_punches() -> void:
	if is_instance_valid(punch_controller):
		punch_controller.refill_charges()


func refresh_punch() -> void:
	if is_instance_valid(punch_controller):
		punch_controller.refresh_after_hit()


func is_ziplining() -> bool:
	return state == State.ZIPLINING


func teleport_to(new_position: Vector2) -> void:
	if is_instance_valid(punch_controller):
		punch_controller.cancel_punch()
	if is_instance_valid(active_zipline):
		active_zipline.clear_rider()
	active_zipline = null

	if zipline_tween:
		zipline_tween.kill()
	if control_tween:
		control_tween.kill()

	change_state(State.NORMAL)
	global_position = new_position
	velocity = Vector2.ZERO
	set_body_height(standing_height)
	sprite.position.y = normal_anim_pos.y
	floor_snap_length = floor_snap_distance

	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	wall_bounce_cooldown_timer = 0.0
	zipline_regrab_timer = 0.0
	zipline_snap_offset = Vector2.ZERO
	zipline_progress = 0.0
	zipline_speed = 0.0
	launch_pending = false
	was_on_floor = false
	just_landed = false
	jump_cut_enabled = true
	current_run_speed = run_speed
	horizontal_speed_limit = max_horizontal_speed
	velocity_before_move = Vector2.ZERO
	control_strength = 1.0
	afterimage_timer = 0.0
	one_shot_timer = 0.0

	for afterimage in active_afterimages:
		afterimage.hide()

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


func rest_scale_for(_for_state: State) -> Vector2:
	return Vector2.ONE


func on_landed(impact_speed: float) -> void:
	landed.emit(impact_speed)
	if is_instance_valid(punch_controller):
		punch_controller.on_player_landed(impact_speed)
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
	update_zipline_grip()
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


func update_zipline_grip() -> void:
	if state != State.ZIPLINING:
		zipline_grip.visible = false
		return

	zipline_grip.visible = true
	var hand_position := Vector2(facing_direction * 10.0, -56.0)
	var cable_position := to_local(zipline_hanging_position() - Vector2.DOWN * zipline_hang_distance)
	zipline_grip.points = PackedVector2Array([hand_position, cable_position])


func update_tilt(delta: float) -> void:
	var target_tilt := 0.0
	if state == State.ZIPLINING:
		var ride_strength := clampf(absf(zipline_speed) / zipline_max_speed, 0.0, 1.0)
		target_tilt = facing_direction * lerpf(0.16, 0.3, ride_strength)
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
	if speed_tier != SpeedTier.INSANE:
		afterimage_timer = 0.0
		return

	afterimage_timer -= delta
	if afterimage_timer <= 0.0:
		afterimage_timer = afterimage_interval
		spawn_afterimage()


func spawn_afterimage() -> void:
	var ghost: Afterimage
	if active_afterimages.size() < maxi(max_active_afterimages, 1):
		ghost = AFTERIMAGE_SCENE.instantiate() as Afterimage
		get_parent().add_child(ghost)
	else:
		ghost = active_afterimages.pop_front()

	active_afterimages.append(ghost)
	ghost.setup(sprite, afterimage_color)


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
