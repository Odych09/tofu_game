extends CharacterBody2D
class_name ToxicBarrel

enum State {
	WAITING,
	ROLLING,
	DEFLECTED,
	POPPED,
}

@export var roll_speed := 520.0
@export var deflect_speed := 1900.0
@export var activate_distance := 1300.0
@export var gravity := 2400.0
@export var points := 150
@export var fall_limit_y := 3000.0

@onready var visual: Node2D = $Visual
@onready var hurtbox: Area2D = $Hurtbox
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var debris: CPUParticles2D = $Debris

var player: CharacterBody2D
var state := State.WAITING
var spawn_position := Vector2.ZERO
var deflect_direction := 1.0
var deflect_time := 0.0


func _ready() -> void:
	spawn_position = global_position
	connect_to_level.call_deferred()


func connect_to_level() -> void:
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player:
		add_collision_exception_with(player)
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.player_died.connect(reset)


func _physics_process(delta: float) -> void:
	if state == State.POPPED or player == null:
		return

	match state:
		State.WAITING:
			wake_up_if_player_is_close()
		State.ROLLING:
			velocity.x = -roll_speed
		State.DEFLECTED:
			velocity.x = deflect_direction * deflect_speed
			deflect_time += delta
			break_things_in_the_way()

	velocity.y += gravity * delta
	move_and_slide()
	visual.rotation += velocity.x / 45.0 * delta

	if state == State.ROLLING:
		kill_player_on_touch()
	if is_on_wall() and state != State.WAITING:
		pop()
	if global_position.y > fall_limit_y or deflect_time > 3.0:
		pop()


func wake_up_if_player_is_close() -> void:
	var distance := global_position.x - player.global_position.x
	if distance > 0.0 and distance <= activate_distance:
		state = State.ROLLING


func kill_player_on_touch() -> void:
	for body in hurtbox.get_overlapping_bodies():
		if LevelUtils.is_player(body):
			var manager := LevelUtils.get_manager(get_tree())
			if manager:
				manager.kill_player()


func break_things_in_the_way() -> void:
	for body in hurtbox.get_overlapping_bodies():
		hit_target(body)
	for area in hurtbox.get_overlapping_areas():
		hit_target(area)


func hit_target(target: Node) -> void:
	if target == self or LevelUtils.is_player(target):
		return
	if target is ToxicBarrel:
		if target.state != State.POPPED:
			target.pop()
		return
	if target.has_method("take_punch"):
		var was_hit: bool = target.take_punch(2.0, Vector2(deflect_direction, 0.0), player)
		if was_hit:
			var manager := LevelUtils.get_manager(get_tree())
			if manager:
				manager.register_action("DEFLECT", points)


func take_punch(_power: float, direction: Vector2, puncher) -> bool:
	if state == State.POPPED or state == State.DEFLECTED:
		return false

	state = State.DEFLECTED
	deflect_time = 0.0
	deflect_direction = -1.0 if direction.x < 0.0 else 1.0
	velocity = Vector2(deflect_direction * deflect_speed, -300.0)
	visual.modulate = Color(2.5, 2.5, 2.5, 1.0)
	create_tween().tween_property(visual, "modulate", Color.WHITE, 0.2)
	puncher.refresh_punch()
	return true


func pop() -> void:
	if state == State.POPPED:
		return
	state = State.POPPED
	debris.emitting = true
	visual.visible = false
	shape.set_deferred("disabled", true)


func reset() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	state = State.WAITING
	deflect_time = 0.0
	visual.visible = true
	visual.rotation = 0.0
	debris.emitting = false
	shape.set_deferred("disabled", false)
	reset_physics_interpolation()
