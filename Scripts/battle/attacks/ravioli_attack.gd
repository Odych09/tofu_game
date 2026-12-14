class_name RavioliAttack
extends Node
## Base for Ravioli's attack patterns. A pattern is just a script that waits for beats and spawns things.
## Subclasses override run(); everything else here is shared spawning helpers.

const BULLET_SCENE := preload("res://Scenes/battle/bullet.tscn")
const HAZARD_SCENE := preload("res://Scenes/battle/hazard.tscn")

const TEX_MEATBALL := preload("res://Assets/battle/bullets/bullet_meatball.png")
const TEX_PIGEON := preload("res://Assets/battle/bullets/bullet_pigeon.png")
const TEX_PIGEON_DROP := preload("res://Assets/battle/bullets/bullet_pigeon_drop.png")
const TEX_CHEESE := preload("res://Assets/battle/bullets/bullet_cheese.png")
const TEX_TRAP_OPEN := preload("res://Assets/battle/bullets/hazard_trap_open.png")
const TEX_TRAP_SNAP := preload("res://Assets/battle/bullets/hazard_trap_snap.png")
const TEX_CAN := preload("res://Assets/battle/bullets/bullet_can.png")
const TEX_LID := preload("res://Assets/battle/bullets/bullet_lid.png")
const TEX_CART := preload("res://Assets/battle/bullets/bullet_cart.png")
const TEX_NOODLE := preload("res://Assets/battle/bullets/hazard_noodle.png")

const BEAT := BattleTimeline.BEAT
const MEATBALL_GRAVITY := 1800.0

@export var box_size := Vector2(640, 340)
@export var soul_mode := Soul.Mode.FREE

var battle: RavioliBattle
var start_time := 0.0


## Override this. Beat 0 is start_time, which is always on a bar line of the music.
func run() -> void:
	pass


func at_beat(beats: float) -> void:
	await battle.music.wait_until(start_time + beats * BEAT)


func arena() -> Rect2:
	return battle.box.get_inner_rect()


func soul_position() -> Vector2:
	return battle.soul.global_position


func make_bullet(texture: Texture2D, damage := 4) -> Bullet:
	var bullet := BULLET_SCENE.instantiate() as Bullet
	bullet.texture = texture
	bullet.damage = damage
	bullet.despawn_rect = Rect2(-300, -300, 2520, 1700)
	battle.bullets.add_child(bullet)
	return bullet


func make_hazard(center: Vector2, size: Vector2, warn_beats: float, angle := 0.0) -> BattleHazard:
	var hazard := HAZARD_SCENE.instantiate() as BattleHazard
	hazard.warning_time = warn_beats * BEAT
	battle.bullets.add_child(hazard)
	hazard.setup(center, size, angle)
	return hazard


## A harmless flashing strip that shows where something is about to come through.
func make_warning_strip(center: Vector2, size: Vector2, warn_beats: float) -> void:
	var strip := make_hazard(center, size, warn_beats)
	strip.damage = 0
	strip.active_time = 0.0
	strip.linger_time = 0.2


func lob_meatball(target_x: float, flight_time := 1.0) -> void:
	if battle.aborted:
		return
	var inner := arena()
	var landing := Vector2(clampf(target_x, inner.position.x + 30.0, inner.end.x - 30.0), inner.end.y - 18.0)
	var start := battle.ravioli.global_position + Vector2(90, 30)
	var launch_velocity := (landing - start) / flight_time - Vector2(0, MEATBALL_GRAVITY * flight_time * 0.5)
	var ball := make_bullet(TEX_MEATBALL, 4)
	ball.set_circle_hitbox(13.0)
	ball.acceleration = Vector2(0, MEATBALL_GRAVITY)
	ball.floor_y = landing.y
	ball.bounces_left = 2
	ball.spin = 6.0
	ball.launch(start, launch_velocity)
	var marker_size := Vector2(70, 14)
	make_warning_strip(landing + Vector2(0, 14), marker_size, flight_time / BEAT)


func slap(center: Vector2, size: Vector2, warn_beats: float, angle := 0.0) -> void:
	if battle.aborted:
		return
	var noodle := make_hazard(center, size, warn_beats, angle)
	noodle.damage = 5
	noodle.warning_texture = TEX_NOODLE
	noodle.active_texture = TEX_NOODLE
	noodle.active_time = 0.3
	get_tree().create_timer(warn_beats * BEAT).timeout.connect(battle.sfx.play.bind(&"noodle_slap"))


func slap_horizontal(y: float, warn_beats: float) -> void:
	var inner := arena()
	slap(Vector2(inner.get_center().x, clampf(y, inner.position.y + 28, inner.end.y - 28)), Vector2(inner.size.x, 56), warn_beats)


func slap_vertical(x: float, warn_beats: float) -> void:
	var inner := arena()
	slap(Vector2(clampf(x, inner.position.x + 28, inner.end.x - 28), inner.get_center().y), Vector2(56, inner.size.y), warn_beats)


func slap_diagonal(rising: bool, warn_beats: float) -> void:
	var inner := arena()
	var angle := atan2(-inner.size.y, inner.size.x) if rising else atan2(inner.size.y, inner.size.x)
	slap(inner.get_center(), Vector2(inner.size.length() + 40.0, 56), warn_beats, angle)


func launch_cart(lane_y: float, from_left: bool, warn_beats := 1.0, speed := 560.0) -> void:
	if battle.aborted:
		return
	var inner := arena()
	make_warning_strip(Vector2(inner.get_center().x, lane_y), Vector2(inner.size.x, 90), warn_beats)
	await get_tree().create_timer(warn_beats * BEAT).timeout
	if battle.aborted:
		return
	var cart := make_bullet(TEX_CART, 5)
	cart.set_box_hitbox(Vector2(110, 66))
	cart.sprite.flip_h = not from_left
	cart.despawn_rect = inner.grow(220)
	var edge := inner.position.x - 100.0 if from_left else inner.end.x + 100.0
	cart.launch(Vector2(edge, lane_y), Vector2(speed if from_left else -speed, 0))
	battle.sfx.play(&"whoosh")
