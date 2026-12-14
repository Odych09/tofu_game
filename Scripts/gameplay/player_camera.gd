extends Camera2D
class_name PlayerCamera

@export_group("Framing")
@export_range(0.5, 0.95) var feet_screen_position := 0.8

@export_group("Zoom")
@export var base_zoom := 1.0
@export var fast_zoom := 0.82
@export var zoom_out_start_speed := 900.0
@export var zoom_out_full_speed := 2600.0
@export var zoom_smoothing := 4.0

@export_group("Look Ahead")
@export var look_ahead_per_speed := 0.15
@export var max_look_ahead := 320.0
@export var look_ahead_smoothing := 5.0
@export var vertical_look_per_speed := 0.06
@export var max_vertical_look := 140.0

@export_group("Vertical Follow")
@export var vertical_follow_speed := 7.0
@export var max_vertical_lag := 240.0

@export_group("Shake")
@export var shake_decay := 6.0

var target_body: CharacterBody2D
var look_ahead := Vector2.ZERO
var followed_y := 0.0
var vertical_lag := 0.0
var current_zoom := 1.0
var shake_strength := 0.0
var kick_offset := Vector2.ZERO
var zoom_punch := 0.0
var kick_tween: Tween
var zoom_tween: Tween

var is_position_frozen := false
var _frozen_world_pos := Vector2.ZERO
var _freeze_timer: SceneTreeTimer


func _ready() -> void:
	target_body = get_parent() as CharacterBody2D
	position = Vector2.ZERO
	position_smoothing_enabled = false
	current_zoom = base_zoom
	zoom = Vector2.ONE * current_zoom
	snap_to_target()


func snap_to_target() -> void:
	if target_body == null:
		return
	followed_y = target_body.global_position.y
	vertical_lag = 0.0
	look_ahead = Vector2.ZERO
	_frozen_world_pos = global_position + offset


func freeze_position(duration: float, release_snap := true) -> void:
	if duration <= 0.0:
		return

	if not is_position_frozen:
		_frozen_world_pos = global_position + offset
		is_position_frozen = true

	if _freeze_timer and _freeze_timer.timeout.is_connected(_on_freeze_timeout):
		_freeze_timer.timeout.disconnect(_on_freeze_timeout)

	_freeze_timer = get_tree().create_timer(duration)
	_freeze_timer.timeout.connect(_on_freeze_timeout.bind(release_snap), CONNECT_ONE_SHOT)


func unfreeze_position(snap_on_release := true) -> void:
	if _freeze_timer and _freeze_timer.timeout.is_connected(_on_freeze_timeout):
		_freeze_timer.timeout.disconnect(_on_freeze_timeout)
	_freeze_timer = null
	is_position_frozen = false
	if snap_on_release:
		snap_to_target()


func _on_freeze_timeout(snap_on_release: bool) -> void:
	_freeze_timer = null
	is_position_frozen = false
	if snap_on_release:
		snap_to_target()


func _physics_process(delta: float) -> void:
	if target_body == null:
		return

	if is_position_frozen:
		if target_body:
			followed_y = target_body.global_position.y
			vertical_lag = 0.0
		return

	update_look_ahead(delta)
	update_vertical_follow(delta)


func _process(delta: float) -> void:
	if target_body == null:
		return

	update_zoom(delta)
	update_shake(delta)


func update_look_ahead(delta: float) -> void:
	var target_velocity := target_body.velocity
	var wanted := Vector2(
		clampf(target_velocity.x * look_ahead_per_speed, -max_look_ahead, max_look_ahead),
		clampf(target_velocity.y * vertical_look_per_speed, -max_vertical_look, max_vertical_look)
	)

	var blend := 1.0 - exp(-look_ahead_smoothing * delta)
	look_ahead.x = lerpf(look_ahead.x, wanted.x, blend)
	look_ahead.y = lerpf(look_ahead.y, wanted.y, blend)


func update_vertical_follow(delta: float) -> void:
	var player_y := target_body.global_position.y
	followed_y = lerpf(followed_y, player_y, 1.0 - exp(-vertical_follow_speed * delta))
	vertical_lag = clampf(followed_y - player_y, -max_vertical_lag, max_vertical_lag)
	followed_y = player_y + vertical_lag


func update_zoom(delta: float) -> void:
	var speed := absf(target_body.velocity.x)
	var zoom_out_amount := clampf(inverse_lerp(zoom_out_start_speed, zoom_out_full_speed, speed), 0.0, 1.0)
	var wanted_zoom := lerpf(base_zoom, fast_zoom, zoom_out_amount)

	current_zoom = lerpf(current_zoom, wanted_zoom, 1.0 - exp(-zoom_smoothing * delta))
	zoom = Vector2.ONE * (current_zoom + zoom_punch)


func update_shake(delta: float) -> void:
	var shake_offset := Vector2.ZERO
	if shake_strength > 0.1:
		shake_offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength
		shake_strength = lerpf(shake_strength, 0.0, 1.0 - exp(-shake_decay * delta))
	else:
		shake_strength = 0.0

	if is_position_frozen:
		offset = (_frozen_world_pos - global_position) + kick_offset + shake_offset
		return

	var screen_height := get_viewport_rect().size.y
	var framing_offset := Vector2(0.0, -(feet_screen_position - 0.5) * screen_height / zoom.y)
	offset = framing_offset + look_ahead + Vector2(0.0, vertical_lag) + kick_offset + shake_offset


func shake(strength: float) -> void:
	shake_strength = maxf(shake_strength, strength)


func kick(direction: Vector2, amount: float, duration := 0.3) -> void:
	if kick_tween:
		kick_tween.kill()
	kick_offset = direction * amount
	kick_tween = create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	kick_tween.tween_property(self, "kick_offset", Vector2.ZERO, duration)


func punch_zoom(amount: float, duration := 0.35) -> void:
	if zoom_tween:
		zoom_tween.kill()
	zoom_punch = amount
	zoom_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	zoom_tween.tween_property(self, "zoom_punch", 0.0, duration)
