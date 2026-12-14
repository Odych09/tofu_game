class_name BattleHazard
extends Area2D
## A rectangle that warns first, then hurts for a moment, then lies there harmlessly. Used for noodles and mousetraps.

const WARNING_COLOR := Color(1.0, 0.25, 0.25)

@export var damage := 4
@export var warning_texture: Texture2D
@export var active_texture: Texture2D
@export var tile_scale := 2.0

var warning_time := 1.0
var active_time := 0.25
var linger_time := 0.35

var _size := Vector2(100, 100)
var _age := 0.0
var _hurting := false

@onready var collision_shape: CollisionShape2D = $CollisionShape


func _ready() -> void:
	add_to_group(&"bullets")
	collision_layer = 0
	var shape := RectangleShape2D.new()
	shape.size = _size
	collision_shape.shape = shape


func setup(center: Vector2, rect_size: Vector2, angle := 0.0) -> void:
	global_position = center
	rotation = angle
	_size = rect_size
	var shape := RectangleShape2D.new()
	shape.size = rect_size
	collision_shape.shape = shape
	reset_physics_interpolation()


func on_touched(soul: Soul) -> void:
	if _hurting:
		soul.take_damage(damage)


func _physics_process(delta: float) -> void:
	_age += delta
	_hurting = _age >= warning_time and _age < warning_time + active_time
	collision_layer = 2 if _hurting else 0
	if _age >= warning_time + active_time + linger_time:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(-_size * 0.5, _size)
	if _age < warning_time:
		_draw_warning(rect)
	elif _hurting:
		_draw_tiled(rect, active_texture, Color.WHITE)
	else:
		var fade := 1.0 - (_age - warning_time - active_time) / linger_time
		_draw_tiled(rect, active_texture, Color(1, 1, 1, clampf(fade, 0.0, 1.0) * 0.5))


func _draw_warning(rect: Rect2) -> void:
	var progress := _age / warning_time
	var pulse := 0.5 + 0.5 * sin(_age * 28.0)
	draw_rect(rect, Color(WARNING_COLOR, 0.12 + 0.22 * progress * pulse))
	draw_rect(rect, Color(WARNING_COLOR, 0.5 + 0.5 * pulse), false, 4.0)
	if warning_texture != null:
		_draw_tiled(rect, warning_texture, Color(1, 1, 1, 0.55))


func _draw_tiled(rect: Rect2, texture: Texture2D, tint: Color) -> void:
	if texture == null:
		draw_rect(rect, tint)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * tile_scale)
	draw_texture_rect(texture, Rect2(rect.position / tile_scale, rect.size / tile_scale), true, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
