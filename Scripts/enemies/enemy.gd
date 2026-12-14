class_name Enemy
extends CharacterBody2D

signal died

@export var move_speed := 160.0
@export var patrol_range := 280.0
@export var gravity := 2400.0
@export var health := 1
@export var points := 200
@export var stompable := true
@export var smash_speed := 1500.0
@export_group("Sounds")
@export var hurt_sound: AudioStream
@export var death_sound: AudioStream
@export var attack_sound: AudioStream

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Area2D = $Hurtbox
@onready var ledge_check: RayCast2D = $LedgeCheck
@onready var audio: AudioStreamPlayer2D = $Audio

var direction := -1.0
var hits_left := 0
var is_dead := false
var stun_time := 0.0
var spawn_position := Vector2.ZERO


func _ready() -> void:
	spawn_position = global_position
	hits_left = health
	_connect_level.call_deferred()


func _connect_level() -> void:
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody2D
	if player:
		add_collision_exception_with(player)
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.player_died.connect(respawn)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	velocity.y += gravity * delta
	stun_time = maxf(stun_time - delta, 0.0)
	if stun_time <= 0.0:
		behave(delta)
		play_animation(&"walk" if velocity.x != 0.0 else &"idle")
	move_and_slide()
	for body in hurtbox.get_overlapping_bodies():
		if LevelUtils.is_player(body):
			touch_player(body)


func behave(_delta: float) -> void:
	patrol()


func patrol() -> void:
	ledge_check.position.x = 34.0 * direction
	ledge_check.force_raycast_update()
	var offset := global_position.x - spawn_position.x
	var out_of_range := absf(offset) > patrol_range and signf(offset) == direction
	if out_of_range or is_on_wall() or (is_on_floor() and not ledge_check.is_colliding()):
		direction = -direction
	velocity.x = move_speed * direction
	sprite.flip_h = direction < 0.0


func touch_player(player) -> void:
	if stun_time > 0.0 or not player.is_physics_processing():
		return
	if player.velocity.length() >= smash_speed:
		take_damage(health, player.velocity.normalized())
	elif stompable and player.velocity.y > 0.0 and player.global_position.y < global_position.y - 20.0:
		player.bounce_off_enemy()
		take_damage(1, Vector2.DOWN)
	else:
		attack(player)


func attack(_player) -> void:
	play_sound(attack_sound)
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.kill_player()


func take_punch(_power: float, hit_direction: Vector2, puncher) -> bool:
	if is_dead:
		return false
	puncher.refresh_punch()
	take_damage(1, hit_direction)
	return true


func take_damage(amount: int, hit_direction: Vector2) -> void:
	hits_left -= amount
	if hits_left <= 0:
		die()
		return
	stun_time = 0.3
	velocity = hit_direction * 400.0 + Vector2(0.0, -250.0)
	play_animation(&"hurt")
	play_sound(hurt_sound)


func die() -> void:
	is_dead = true
	play_animation(&"die")
	play_sound(death_sound)
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.register_action("SQUEAKY CLEAN", points)
	SaveData.add_kill()
	died.emit()
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.6, 0.2), 0.15)
	tween.tween_callback(_set_active.bind(false))


func respawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	hits_left = health
	is_dead = false
	stun_time = 0.0
	sprite.scale = Vector2.ONE
	_set_active(true)
	reset_physics_interpolation()


func _set_active(active: bool) -> void:
	sprite.visible = active
	collision_layer = 2 if active else 0


func play_animation(animation: StringName) -> void:
	if sprite.sprite_frames.has_animation(animation) and sprite.animation != animation:
		sprite.play(animation)


func play_sound(stream: AudioStream) -> void:
	if stream:
		audio.stream = stream
		audio.play()
