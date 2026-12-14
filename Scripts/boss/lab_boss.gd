extends Node2D
class_name LabBoss

signal health_changed(current: int, maximum: int)
signal phase_changed(phase: int)
signal defeated

const IMPACT_SCENE := preload("res://Scenes/entities/punch_impact.tscn")

@export var max_health := 15
@export var barrel_scene: PackedScene
@export var big_barrel_scene: PackedScene
@export var hand_offset := Vector2(-110.0, 50.0)

@onready var sprite: Sprite2D = $Sprite2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var arena: BarrelBossLevel
var player: CharacterBody2D
var health := 0
var phase := 1
var is_active := false
var is_dead := false
var attack_timer := 2.0
var pending_attack := Callable()


func _ready() -> void:
	health = max_health
	animation_player.play(&"idle")


func start_fight() -> void:
	is_active = true
	attack_timer = 1.5
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	if not is_active or is_dead:
		return

	attack_timer -= delta
	if attack_timer > 0.0:
		return

	if pending_attack.is_valid():
		pending_attack.call()
		pending_attack = Callable()
		animation_player.play(&"throw")
		animation_player.queue(&"idle")
		attack_timer = recover_time()
	else:
		pending_attack = pick_attack()
		animation_player.play(&"windup")
		attack_timer = windup_time()


func windup_time() -> float:
	return [0.6, 0.5, 0.4][phase - 1]


func recover_time() -> float:
	return [2.3, 1.8, 1.4][phase - 1]


func pick_attack() -> Callable:
	if phase == 1:
		return throw_rolling
	if phase == 2:
		return throw_rolling if randf() < 0.45 else throw_lob
	var roll := randi() % 4
	if roll == 0:
		return throw_big
	if roll == 1:
		return throw_double_lob
	if roll == 2:
		return throw_lob
	return throw_rolling


func spawn_barrel(is_big: bool) -> BossBarrel:
	var barrel := (big_barrel_scene if is_big else barrel_scene).instantiate() as BossBarrel
	barrel.boss = self
	arena.barrels.add_child(barrel)
	barrel.global_position = global_position + hand_offset
	return barrel


func throw_rolling() -> void:
	if arena.floor_y_at(global_position.x - 300.0) == INF:
		throw_lob()
		return
	spawn_barrel(false).launch_dropped()


func throw_big() -> void:
	if arena.floor_y_at(global_position.x - 300.0) == INF:
		throw_lob()
		return
	spawn_barrel(true).launch_dropped()


func throw_lob() -> void:
	var target := player.global_position + Vector2(player.velocity.x * 0.2, -30.0)
	target.x = minf(target.x, global_position.x - 250.0)
	spawn_barrel(false).launch_lobbed(target, randf_range(0.95, 1.2))


func throw_double_lob() -> void:
	throw_lob()
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		if not is_dead:
			throw_lob())


func phase_for_health() -> int:
	var ratio := float(health) / float(max_health)
	if ratio > 0.66:
		return 1
	if ratio > 0.33:
		return 2
	return 3


func take_barrel_hit(damage: int, hit_position: Vector2) -> void:
	if is_dead:
		return
	health = maxi(health - damage, 0)
	health_changed.emit(health, max_health)

	var impact := IMPACT_SCENE.instantiate() as Node2D
	arena.add_child(impact)
	impact.global_position = hit_position
	impact.scale = Vector2.ONE * 2.2
	arena.on_boss_hit()

	if health == 0:
		die()
		return

	animation_player.play(&"hurt")
	animation_player.queue(&"idle")
	var new_phase := phase_for_health()
	if new_phase != phase:
		phase = new_phase
		pending_attack = Callable()
		attack_timer = 3.2
		phase_changed.emit(phase)


func die() -> void:
	is_dead = true
	pending_attack = Callable()
	animation_player.play(&"defeat")
	defeated.emit()
