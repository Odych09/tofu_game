class_name ObjectStreamer
extends Node

const CONTAINERS := ["collectible", "enemy", "hopper_enemy", "hazard", "breakable", "launch_pad", "zipline", "Enemies", "pads"]
const POP_IN := ["collectible", "enemy", "hopper_enemy", "Enemies"]

@export var wake_padding := 350.0
@export var sleep_padding := 1000.0
@export var tick_time := 0.12

var entries: Array[Node2D] = []
var awake := {}
var elapsed := 0.0


func _ready() -> void:
	for container_name in CONTAINERS:
		var container := get_parent().get_node_or_null(container_name)
		if container:
			entries.append_array(container.get_children())
	for entry in entries:
		set_awake(entry, false, false)
	refresh.call_deferred(false)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= tick_time:
		elapsed = 0.0
		refresh(true)


func refresh(animate: bool) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var center := player.global_position if player else camera.get_screen_center_position()
	var half := get_viewport().get_visible_rect().size / camera.zoom / 2.0
	var wake := Rect2(center - half - Vector2.ONE * wake_padding, (half + Vector2.ONE * wake_padding) * 2.0)
	var sleep := Rect2(center - half - Vector2.ONE * sleep_padding, (half + Vector2.ONE * sleep_padding) * 2.0)
	for entry in entries:
		if not is_instance_valid(entry):
			continue
		var is_awake: bool = awake.get(entry, false)
		if not is_awake and wake.has_point(entry.global_position):
			set_awake(entry, true, animate)
		elif is_awake and not sleep.has_point(entry.global_position):
			set_awake(entry, false, false)


func set_awake(entry: Node2D, value: bool, animate: bool) -> void:
	awake[entry] = value
	entry.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	entry.visible = value
	if not (value and animate):
		entry.modulate.a = 1.0
		return
	entry.modulate.a = 0.0
	var tween := entry.create_tween().set_parallel(true)
	tween.tween_property(entry, "modulate:a", 1.0, 0.2)
	if entry.get_parent().name in POP_IN:
		entry.scale = Vector2(0.2, 0.2)
		tween.tween_property(entry, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
