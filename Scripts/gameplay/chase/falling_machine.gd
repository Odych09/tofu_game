extends AnimatableBody2D
class_name FallingMachine

enum State {
	HANGING,
	TELEGRAPH,
	FALLING,
	LANDED,
}


@export var size := Vector2(260.0, 120.0)
@export var drop_height := 900.0
@export var trigger_distance := 2000.0
@export var min_clearance := 700.0
@export var telegraph_time := 0.6
@export var fall_time := 0.35

@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $Visual
@onready var crush_zone: Area2D = $CrushZone
@onready var crush_shape: CollisionShape2D = $CrushZone/CollisionShape2D
@onready var warning: ColorRect = $Warning

var player: CharacterBody2D
var landing_position := Vector2.ZERO
var state := State.HANGING
var drop_tween: Tween


func _ready() -> void:
	landing_position = position

	var rectangle := shape.shape as RectangleShape2D
	rectangle.size = size
	shape.position = size / 2.0
	visual.size = size

	var crush_rectangle := crush_shape.shape as RectangleShape2D
	crush_rectangle.size = size + Vector2(20.0, 20.0)
	crush_shape.position = size / 2.0

	warning.top_level = true
	warning.size = Vector2(size.x, 16.0)
	warning.visible = false

	hang_up()
	connect_to_level.call_deferred()


func connect_to_level() -> void:
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	var manager := LevelUtils.get_manager(get_tree())
	if manager:
		manager.player_died.connect(reset)


func hang_up() -> void:
	state = State.HANGING
	position = landing_position + Vector2(0.0, -drop_height)
	visual.position = Vector2.ZERO
	crush_zone.monitoring = false
	warning.visible = false
	reset_physics_interpolation()


func _physics_process(_delta: float) -> void:
	if player == null:
		return

	if state == State.HANGING:
		var distance := landing_position.x - player.global_position.x
		if distance <= trigger_distance and distance >= min_clearance:
			start_drop()

	if state == State.FALLING:
		for body in crush_zone.get_overlapping_bodies():
			if LevelUtils.is_player(body):
				var manager := LevelUtils.get_manager(get_tree())
				if manager:
					manager.kill_player()


func start_drop() -> void:
	state = State.TELEGRAPH
	warning.global_position = landing_position + Vector2(0.0, size.y - 16.0)
	warning.visible = true

	if drop_tween:
		drop_tween.kill()
	drop_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	for i in 6:
		var offset := 8.0 if i % 2 == 0 else -8.0
		drop_tween.tween_property(visual, "position:x", offset, telegraph_time / 6.0)
	drop_tween.tween_property(visual, "position:x", 0.0, 0.02)
	drop_tween.tween_callback(begin_fall)
	drop_tween.tween_property(self, "position", landing_position, fall_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop_tween.tween_callback(land)


func begin_fall() -> void:
	state = State.FALLING
	crush_zone.monitoring = true


func land() -> void:
	state = State.LANDED
	crush_zone.monitoring = false
	warning.visible = false
	if player and player.camera:
		player.camera.shake(10.0)


func reset() -> void:
	if drop_tween:
		drop_tween.kill()
	hang_up()
