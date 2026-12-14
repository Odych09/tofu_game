extends CanvasLayer
class_name ScreenWipe


@onready var wipe_rect: ColorRect = $Wipe

const SCENE_PATH := "res://Scenes/ui/screen_wipe.tscn"
const LOADING_PATH := "res://Scenes/ui/loading_screen.tscn"
const COVER_TIME := 0.35
const REVEAL_TIME := 0.4

static var is_busy := false

var wipe_material: ShaderMaterial


static func go_to(tree: SceneTree, scene_path: String) -> void:
	var target := scene_path
	if scene_path.begins_with("res://Scenes/levels/") and not ResourceLoader.has_cached(scene_path):
		LoadingScreen.target_path = scene_path
		target = LOADING_PATH
	await run(tree, func() -> void: tree.change_scene_to_file(target))


static func go_to_packed(tree: SceneTree, scene: PackedScene) -> void:
	while is_busy:
		await tree.process_frame
	await run(tree, func() -> void: tree.change_scene_to_packed(scene))


static func run(tree: SceneTree, change: Callable) -> void:
	if is_busy:
		return
	is_busy = true
	var wipe := create_wipe(tree)
	await wipe.cover()
	change.call()
	await tree.process_frame
	await tree.process_frame
	await wipe.reveal()
	wipe.queue_free()
	is_busy = false


static func quit_game(tree: SceneTree) -> void:
	if OS.has_feature("web"):
		return
	var wipe := create_wipe(tree)
	await wipe.cover()
	tree.quit()


static func create_wipe(tree: SceneTree) -> ScreenWipe:
	var wipe := (load(SCENE_PATH) as PackedScene).instantiate() as ScreenWipe
	tree.root.add_child(wipe)
	return wipe


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	wipe_material = wipe_rect.material as ShaderMaterial
	wipe_material.set_shader_parameter("progress", 0.0)
	wipe_material.set_shader_parameter("reveal", 0.0)


func cover() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_method(set_progress, 0.0, 1.0, COVER_TIME)
	await tween.finished


func reveal() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(set_reveal, 0.0, 1.0, REVEAL_TIME)
	await tween.finished


func set_progress(value: float) -> void:
	wipe_material.set_shader_parameter("progress", value)


func set_reveal(value: float) -> void:
	wipe_material.set_shader_parameter("reveal", value)
