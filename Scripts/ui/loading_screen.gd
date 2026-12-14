extends Control
class_name LoadingScreen

const MIN_TIME := 0.9
const TIPS := [
	"PUNCH WALLS TO BREAK THEM",
	"SLIDE UNDER LOW TUNNELS",
	"HIT A WALL AT SPEED TO BOUNCE OFF IT",
	"STOMP SLIME FOR A FREE BOUNCE",
	"CHECKPOINTS ARE YOUR FRIENDS",
]

static var target_path := ""

@onready var bar: ProgressBar = %Bar
@onready var tip: Label = %Tip
@onready var icon: TextureRect = %Icon

var shown_progress := 0.0
var loaded := false
var time := 0.0
var packed: PackedScene


func _ready() -> void:
	tip.text = TIPS.pick_random()
	icon.pivot_offset = icon.size / 2.0
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(icon, "scale", Vector2(1.1, 0.9), 0.35)
	tween.tween_property(icon, "scale", Vector2(0.9, 1.1), 0.35)
	ResourceLoader.load_threaded_request(target_path)


func _process(delta: float) -> void:
	time += delta
	var goal := minf(time / MIN_TIME, 0.9)
	if packed == null:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(target_path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(target_path) as PackedScene
		elif progress.size() > 0:
			goal = minf(goal, maxf(progress[0], 0.1))
	if packed:
		goal = minf(time / MIN_TIME, 1.0)
	shown_progress = move_toward(shown_progress, goal, delta * 1.6)
	bar.value = shown_progress
	if packed and shown_progress >= 1.0 and not loaded:
		loaded = true
		set_process(false)
		ScreenWipe.go_to_packed(get_tree(), packed)
