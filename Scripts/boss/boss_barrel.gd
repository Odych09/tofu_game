extends CharacterBody2D
class_name BossBarrel

enum State {
	LOBBED,
	ROLLING,
	RETURNING,
	POPPED,
}

const IMPACT_SCENE := preload("res://Scenes/entities/punch_impact.tscn")

@export var is_big := false
@export var gravity := 2600.0
@export var roll_speed := 520.0
@export var return_speed := 1900.0
## Big barrels ignore weak punches. Quick punches are about 0.4-0.5, charged ones reach 1.0+.
@export var big_power_needed := 0.75
@export var damage := 1
@export var radius := 52.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var debris: CPUParticles2D = $Debris

var state := State.ROLLING
var boss: LabBoss
var player: CharacterBody2D
var camera: Camera2D


func _ready() -> void:
	add_to_group("boss_barrels")
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	camera = get_viewport().get_camera_2d()
	animation_player.play(&"spawn")


func launch_dropped() -> void:
	state = State.LOBBED
	velocity = Vector2(-roll_speed * 0.9, -260.0)


func launch_lobbed(target: Vector2, flight_time: float) -> void:
	state = State.LOBBED
	var offset := target - global_position
	velocity.x = offset.x / flight_time
	velocity.y = (offset.y - 0.5 * gravity * flight_time * flight_time) / flight_time


func _physics_process(delta: float) -> void:
	match state:
		State.LOBBED, State.ROLLING:
			move_along_world(delta)
		State.RETURNING:
			fly_back_to_boss(delta)


func move_along_world(delta: float) -> void:
	velocity.y += gravity * delta
	if state == State.ROLLING:
		velocity.x = -roll_speed
	move_and_slide()
	sprite.rotation += velocity.x / radius * delta

	if state == State.LOBBED and is_on_floor():
		state = State.ROLLING
	elif state == State.ROLLING and is_on_wall():
		pop()
		return

	if player and hurtbox.overlaps_body(player):
		var manager := LevelUtils.get_manager(get_tree())
		if manager:
			manager.kill_player()

	if camera and (global_position.x < camera.global_position.x - 1400.0 or global_position.y > camera.global_position.y + 1400.0):
		queue_free()


func fly_back_to_boss(delta: float) -> void:
	if boss == null or boss.is_dead:
		pop()
		return

	var to_boss := boss.global_position - global_position
	var step := return_speed * delta
	sprite.rotation += 18.0 * delta
	if to_boss.length() <= step + 80.0:
		boss.take_barrel_hit(damage, global_position)
		state = State.POPPED
		queue_free()
		return
	global_position += to_boss.normalized() * step

	for other in get_tree().get_nodes_in_group("boss_barrels"):
		var barrel := other as BossBarrel
		if barrel != self and barrel.state in [State.LOBBED, State.ROLLING] and global_position.distance_to(barrel.global_position) < 100.0:
			barrel.pop()
			spawn_impact(barrel.global_position, 1.0)


func take_punch(power: float, _direction: Vector2, _puncher: Node) -> bool:
	if state == State.RETURNING or state == State.POPPED:
		return false
	if is_big and power < big_power_needed:
		animation_player.play(&"clank")
		return false

	state = State.RETURNING
	collision.set_deferred("disabled", true)
	animation_player.play(&"return")
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.register_action("BARREL BACK", 200)
	return true


func pop() -> void:
	if state == State.POPPED:
		return
	state = State.POPPED
	debris.restart()
	sprite.visible = false
	collision.set_deferred("disabled", true)
	get_tree().create_timer(0.7, false).timeout.connect(queue_free)


func spawn_impact(at: Vector2, impact_scale: float) -> void:
	var impact := IMPACT_SCENE.instantiate() as Node2D
	get_parent().add_child(impact)
	impact.global_position = at
	impact.scale = Vector2.ONE * impact_scale
