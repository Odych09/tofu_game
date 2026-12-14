class_name Soul
extends Area2D
## McDaniel's heart. It moves itself and keeps track of its own HP; the battle only tells it where it may go.

signal hp_changed(current: int, maximum: int)
signal damaged(amount: int)
signal healed(amount: int)
signal died

enum Mode { FREE, GRAVITY }

const HALF_SIZE := 16.0
const PLATFORM_TINT := Color(0.6, 0.78, 1.0)

@export var max_hp := 20
@export var speed := 340.0
@export var focus_speed := 170.0
@export var fall_gravity := 2400.0
@export var jump_speed := 820.0

var hp := 20
var mode := Mode.FREE
var bounds := Rect2()
var active := false
var invincible := false

var _velocity := Vector2.ZERO
var _on_floor := false

@onready var sprite: Sprite2D = $Sprite
@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	hp = max_hp
	visible = false
	_update_frame()


func appear_at(spot: Vector2) -> void:
	position = spot
	reset_physics_interpolation()
	_velocity = Vector2.ZERO
	visible = true
	active = true
	animation_player.play(&"appear")


func vanish() -> void:
	active = false
	visible = false
	set_mode(Mode.FREE)


func set_bounds(inner_rect: Rect2) -> void:
	bounds = inner_rect.grow(-HALF_SIZE)


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	sprite.self_modulate = PLATFORM_TINT if mode == Mode.GRAVITY else Color.WHITE
	_velocity = Vector2.ZERO


func take_damage(amount: int) -> void:
	if not active or invincible:
		return
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	damaged.emit(amount)
	_update_frame()
	if hp == 0:
		_die()
	else:
		_blink()


func heal(amount: int) -> void:
	var before := hp
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)
	healed.emit(hp - before)
	_update_frame()


func _blink() -> void:
	invincible = true
	animation_player.play(&"hurt")
	await animation_player.animation_finished
	invincible = false


func _die() -> void:
	active = false
	animation_player.play(&"break")
	await animation_player.animation_finished
	died.emit()


func _update_frame() -> void:
	var ratio := float(hp) / float(max_hp)
	sprite.frame = 0 if ratio > 0.6 else (1 if ratio > 0.3 else 2)


func _physics_process(delta: float) -> void:
	if not active:
		return
	if mode == Mode.FREE:
		_move_free(delta)
	else:
		_move_with_gravity(delta)
	position = position.clamp(bounds.position, bounds.end)
	_touch_overlapping_areas()


func _move_free(delta: float) -> void:
	var direction := Input.get_vector(&"battle_left", &"battle_right", &"battle_up", &"battle_down")
	var current_speed := focus_speed if Input.is_action_pressed(&"battle_cancel") else speed
	position += direction * current_speed * delta


func _move_with_gravity(delta: float) -> void:
	var horizontal := Input.get_axis(&"battle_left", &"battle_right")
	position.x += horizontal * speed * delta
	_on_floor = position.y >= bounds.end.y - 0.5
	var wants_jump := Input.is_action_just_pressed(&"battle_up") or Input.is_action_just_pressed(&"battle_confirm")
	if _on_floor and wants_jump:
		_velocity.y = -jump_speed
	if Input.is_action_just_released(&"battle_up") and _velocity.y < 0.0:
		_velocity.y *= 0.45
	_velocity.y += fall_gravity * delta
	position.y += _velocity.y * delta
	if position.y >= bounds.end.y:
		position.y = bounds.end.y
		_velocity.y = 0.0
	elif position.y <= bounds.position.y:
		_velocity.y = maxf(_velocity.y, 0.0)


func _touch_overlapping_areas() -> void:
	for area in get_overlapping_areas():
		if area.has_method(&"on_touched"):
			area.on_touched(self)
