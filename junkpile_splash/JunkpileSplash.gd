extends Control

signal finished

const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const STAGE_LIFT := 40.0

@export_file("*.tscn") var next_scene_path: String
@export var allow_skip := true

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var backdrop_gears: Node2D = $BackdropGears
@onready var motes: CPUParticles2D = $Motes
@onready var stage: Node2D = $ShakeRoot/Stage
@onready var foreground: Node2D = $ShakeRoot/Foreground
@onready var scrap_rain: CPUParticles2D = $ShakeRoot/Foreground/ScrapRain

var is_leaving := false


func _ready() -> void:
	resized.connect(update_layout)
	animation_player.animation_finished.connect(_on_animation_finished)
	update_layout()
	if not next_scene_path.is_empty():
		ResourceLoader.load_threaded_request(next_scene_path)
	animation_player.play("intro")
	animation_player.advance(0.0)


func update_layout() -> void:
	var fit := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	var visible_design_size := size / fit

	stage.position = Vector2(size.x * 0.5, size.y * 0.5 - STAGE_LIFT * fit)
	stage.scale = Vector2.ONE * fit

	foreground.position = Vector2(size.x * 0.5, size.y)
	foreground.scale = Vector2.ONE * fit
	scrap_rain.position = Vector2(0.0, -visible_design_size.y - 160.0)
	scrap_rain.emission_rect_extents.x = visible_design_size.x * 0.5 + 120.0

	backdrop_gears.position = size * 0.5
	backdrop_gears.scale = Vector2.ONE * fit

	motes.position = size * 0.5
	motes.emission_rect_extents = size * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if not allow_skip or is_leaving:
		return
	if event is InputEventMouseMotion or event is InputEventJoypadMotion:
		return
	if event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		leave()


func leave() -> void:
	if is_leaving:
		return
	is_leaving = true
	animation_player.play("outro")


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == &"intro":
		leave()
	elif animation_name == &"outro":
		go_to_next_scene()


func go_to_next_scene() -> void:
	finished.emit()
	if next_scene_path.is_empty():
		return

	var next_scene := ResourceLoader.load_threaded_get(next_scene_path) as PackedScene
	get_tree().change_scene_to_packed(next_scene)
