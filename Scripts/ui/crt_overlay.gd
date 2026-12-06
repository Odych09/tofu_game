extends CanvasLayer



@export var player_path: NodePath

@export var toggle_key: Key = KEY_F1
@export var enabled_at_start := true
@export var bounce_pulse_pixels := 2.5
@export var dash_pulse_pixels := 1.2

@onready var screen: ColorRect = $Screen

var screen_material: ShaderMaterial
var base_chroma: float = 0.0
var pulse_tween: Tween


func _ready() -> void:
	screen_material = screen.material as ShaderMaterial
	base_chroma = screen_material.get_shader_parameter("chroma_offset_px")
	screen.visible = enabled_at_start

	var player := get_node_or_null(player_path)
	if player == null:
		return
	if player.has_signal("wall_bounced"):
		player.wall_bounced.connect(_on_wall_bounced)
	if player.has_signal("dashed"):
		player.dashed.connect(_on_dashed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == toggle_key:
		screen.visible = not screen.visible


## Briefly splits the colors apart, then eases back to normal. Call it from anywhere
## for your own impacts: get_node("CrtOverlay").pulse(2.0)
func pulse(extra_pixels: float, duration := 0.3) -> void:
	if not screen.visible:
		return
	if pulse_tween:
		pulse_tween.kill()

	pulse_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	pulse_tween.tween_method(set_chroma, base_chroma + extra_pixels, base_chroma, duration)


func set_chroma(pixels: float) -> void:
	# The shader limits this to 6, so clamp to stay inside its range.
	screen_material.set_shader_parameter("chroma_offset_px", clampf(pixels, 0.0, 6.0))


func _on_wall_bounced(impact_speed: float, _direction: float) -> void:
	# Harder hits split the colors more.
	var strength := clampf(impact_speed / 1500.0, 0.5, 1.0)
	pulse(bounce_pulse_pixels * strength, 0.35)


func _on_dashed(_direction: float) -> void:
	pulse(dash_pulse_pixels, 0.2)
