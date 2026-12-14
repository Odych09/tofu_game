extends CanvasLayer


@export var player_path: NodePath

@export var toggle_key: Key = KEY_F1
@export var enabled_at_start := true
@export var bounce_pulse_pixels := 2.5
@export var punch_pulse_pixels := 1.4

@onready var screen: ColorRect = $Screen

var screen_material: ShaderMaterial
var base_chroma: float = 0.0
var pulse_tween: Tween
var normal_values := {}

const VHS_VALUES := {
	"chroma_offset_px": 2.2,
	"luma_smear_px": 3.0,
	"jitter_px": 1.4,
	"wobble_px": 2.0,
	"tape_noise": 0.3,
	"tape_lines": 0.4,
	"roll_strength": 0.25,
	"interlace_strength": 0.2,
	"saturation": 1.3,
}


func _ready() -> void:
	screen_material = screen.material as ShaderMaterial
	base_chroma = screen_material.get_shader_parameter("chroma_offset_px")
	for key in VHS_VALUES:
		normal_values[key] = screen_material.get_shader_parameter(key)
	screen.visible = enabled_at_start and SaveData.crt_enabled
	Cheats.cheat_changed.connect(on_cheat_changed)
	apply_vhs(Cheats.is_active(&"mcdaniel"))

	var player := get_node_or_null(player_path)
	if player == null:
		return
	if player.has_signal("wall_bounced"):
		player.wall_bounced.connect(_on_wall_bounced)
	var punch := player.get_node_or_null("PunchController") as PunchController
	if punch:
		punch.punched.connect(_on_punched)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == toggle_key:
		screen.visible = not screen.visible


func on_cheat_changed(id: StringName, is_on: bool) -> void:
	if id == &"mcdaniel":
		apply_vhs(is_on)


func apply_vhs(is_on: bool) -> void:
	var values := VHS_VALUES if is_on else normal_values
	for key in values:
		screen_material.set_shader_parameter(key, values[key])
	base_chroma = values["chroma_offset_px"]
	if is_on:
		screen.visible = true


func pulse(extra_pixels: float, duration := 0.3) -> void:
	if not screen.visible:
		return
	if pulse_tween:
		pulse_tween.kill()

	pulse_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	pulse_tween.tween_method(set_chroma, base_chroma + extra_pixels, base_chroma, duration)


func set_chroma(pixels: float) -> void:
	screen_material.set_shader_parameter("chroma_offset_px", clampf(pixels, 0.0, 6.0))


func _on_wall_bounced(impact_speed: float, _direction: float) -> void:
	var strength := clampf(impact_speed / 1500.0, 0.5, 1.0)
	pulse(bounce_pulse_pixels * strength, 0.35)


func _on_punched(power: float, _direction: Vector2) -> void:
	var strength := clampf(power / 1.5, 0.35, 1.0)
	pulse(punch_pulse_pixels * strength, 0.22)
