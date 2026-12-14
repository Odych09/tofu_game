class_name Bullet
extends Area2D
## One thing that flies. Attacks create these and set the numbers; the bullet only moves and reports a touch.

@export var damage := 4
@export var heal := 0
@export var texture: Texture2D:
	set(value):
		texture = value
		if is_node_ready():
			$Sprite.texture = value

var velocity := Vector2.ZERO
var acceleration := Vector2.ZERO # gravity for lobbed things
var spin := 0.0
var floor_y := INF # bounces off this height when it has bounces left
var bounces_left := 0
var wall_rect := Rect2() # ricochets inside this rect when set
var despawn_rect := Rect2() # freed once it leaves this rect

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	sprite.texture = texture
	add_to_group(&"bullets")


func set_circle_hitbox(radius: float) -> void:
	var shape := CircleShape2D.new()
	shape.radius = radius
	$CollisionShape.shape = shape


func set_box_hitbox(box_size: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = box_size
	$CollisionShape.shape = shape


func launch(from: Vector2, launch_velocity: Vector2) -> void:
	global_position = from
	velocity = launch_velocity
	reset_physics_interpolation()


func on_touched(soul: Soul) -> void:
	if heal > 0:
		soul.heal(heal)
		queue_free()
	else:
		soul.take_damage(damage)


func _physics_process(delta: float) -> void:
	velocity += acceleration * delta
	position += velocity * delta
	rotation += spin * delta
	_bounce_on_floor()
	_ricochet_in_walls()
	if despawn_rect.has_area() and not despawn_rect.has_point(global_position):
		queue_free()


func _bounce_on_floor() -> void:
	if bounces_left > 0 and global_position.y >= floor_y and velocity.y > 0.0:
		global_position.y = floor_y
		velocity.y = -velocity.y * 0.55
		bounces_left -= 1


func _ricochet_in_walls() -> void:
	if not wall_rect.has_area():
		return
	if global_position.x < wall_rect.position.x or global_position.x > wall_rect.end.x:
		velocity.x = -velocity.x
		global_position.x = clampf(global_position.x, wall_rect.position.x, wall_rect.end.x)
	if global_position.y < wall_rect.position.y or global_position.y > wall_rect.end.y:
		velocity.y = -velocity.y
		global_position.y = clampf(global_position.y, wall_rect.position.y, wall_rect.end.y)
