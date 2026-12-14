extends CanvasLayer

signal overdrive_changed(is_active: bool)

@export var player_path: NodePath

@export_group("What to show")
@export var show_tv := true
@export var show_speed_lines := true
@export var show_action_callouts := false

@export_group("Feedback Meter")
@export var feedback_full_speed := 2500.0
@export var feedback_smoothing := 6.0
@export var overdrive_threshold := 10.9

@export_group("Colors")
@export var cream := Color(1.0, 0.96, 0.85)
@export var yellow := Color(1.0, 0.82, 0.12)
@export var red := Color(0.9, 0.13, 0.1)
@export var maroon := Color(0.1, 0.03, 0.07)
@export var dim_segment_color := Color(0.25, 0.09, 0.12)

@onready var speed_lines: ColorRect = $Control/SpeedLines
@onready var edge_glow: ColorRect = $Control/EdgeGlow

@onready var timer_label: Label = $Control/TimerPlaque/Margin/TimerBox/TimerLabel
@onready var scrap_label: Label = $Control/TimerPlaque/Margin/TimerBox/ScrapLabel

@onready var tv_block: Control = $Control/TvBlock
@onready var tv_frame: ColorRect = $Control/TvBlock/TvFrame
@onready var tv_screen: ColorRect = $Control/TvBlock/TvScreen
@onready var portrait: TextureRect = $Control/TvBlock/Portrait

@onready var combo_block: Control = $Control/ComboBlock
@onready var combo_label: Label = $Control/ComboBlock/ComboCount
@onready var combo_bar: ProgressBar = $Control/ComboBlock/ComboBar

@onready var segment_row: HBoxContainer = $Control/AmpPanel/Margin/Segments

@onready var charge_block: Control = $Control/ChargePlaque
@onready var charge_bar: ProgressBar = $Control/ChargePlaque/Margin/ChargeBar

@onready var callout: PanelContainer = $Control/Callout
@onready var callout_label: Label = $Control/Callout/Margin/CalloutLabel

var player
var manager: LevelManager
var punch: PunchController

var local_time := 0.0
var feedback := 1.0
var overdrive_active := false
var last_combo := 0
var last_direction := 1.0
var speed_lines_level := 0.0
var edge_flash := 0.0
var overdrive_glow := 0.0
var tv_static := 0.0
var portrait_rest_position := Vector2.ZERO
var charge_amount := 0.0

var segments: Array[ColorRect] = []

var speed_lines_material: ShaderMaterial
var edge_glow_material: ShaderMaterial
var tv_frame_material: ShaderMaterial
var tv_screen_material: ShaderMaterial

var callout_tween: Tween
var scrap_tween: Tween
var flash_tween: Tween
var glow_tween: Tween
var static_tween: Tween
var shake_tween: Tween
var combo_tween: Tween
var charge_tween: Tween


func _ready() -> void:
	speed_lines_material = speed_lines.material as ShaderMaterial
	edge_glow_material = edge_glow.material as ShaderMaterial
	tv_frame_material = tv_frame.material as ShaderMaterial
	tv_screen_material = tv_screen.material as ShaderMaterial

	for child in segment_row.get_children():
		if child is ColorRect:
			segments.append(child as ColorRect)

	portrait_rest_position = portrait.position
	tv_block.visible = show_tv
	callout.modulate.a = 0.0
	scrap_label.modulate.a = 0.0
	combo_block.visible = false
	charge_block.modulate.a = 0.0

	connect_to_game.call_deferred()


func connect_to_game() -> void:
	if not player_path.is_empty():
		player = get_node_or_null(player_path)
	if player == null:
		for node in get_tree().root.find_children("*", "CharacterBody2D", true, false):
			if LevelUtils.is_player(node):
				player = node
				break
	if player == null:
		push_warning("Hud: no player found. Set player_path on the Hud node.")
		return

	player.wall_bounced.connect(_on_wall_bounced)
	player.speed_tier_changed.connect(_on_speed_tier_changed)

	manager = LevelUtils.get_manager(get_tree())
	if manager:
		manager.action_scored.connect(_on_action_scored)
		manager.collectibles_changed.connect(_on_collectibles_changed)
		manager.player_died.connect(_on_player_died)
		manager.level_completed.connect(_on_level_completed)


func _process(delta: float) -> void:
	local_time += delta
	var shown_time := manager.elapsed_time if manager else local_time
	timer_label.text = format_time(shown_time)

	if player == null:
		return

	find_punch()

	var speed := absf(player.velocity.x)
	if absf(player.velocity.x) > 1.0:
		last_direction = signf(player.velocity.x)

	update_combo()
	update_feedback(delta, speed)
	update_shaders(delta, speed)


func find_punch() -> void:
	if punch != null:
		return
	punch = player.get_node_or_null("PunchController") as PunchController
	if punch:
		punch.charge_changed.connect(_on_charge_changed)


func show_callout(text: String, color := Color.WHITE) -> void:
	if callout_tween:
		callout_tween.kill()

	callout_label.text = text
	callout_label.add_theme_color_override("font_color", color)

	callout.reset_size()
	callout.pivot_offset = callout.size / 2.0
	callout.rotation = deg_to_rad(randf_range(-3.0, 3.0))
	callout.scale = Vector2(1.5, 1.5)
	callout.modulate.a = 1.0

	callout_tween = create_tween()
	callout_tween.tween_property(callout, "scale", Vector2.ONE, 0.2) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	callout_tween.tween_interval(0.7)
	callout_tween.tween_property(callout, "modulate:a", 0.0, 0.3)


func react_tv(shake_pixels: float, static_amount: float) -> void:
	if shake_tween:
		shake_tween.kill()
	portrait.position = portrait_rest_position + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_pixels
	shake_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	shake_tween.tween_property(portrait, "position", portrait_rest_position, 0.4)

	if static_tween:
		static_tween.kill()
	tv_static = static_amount
	static_tween = create_tween()
	static_tween.tween_property(self, "tv_static", 0.0, 0.5)


func format_time(seconds_total: float) -> String:
	var minutes := int(seconds_total / 60.0)
	var seconds := fmod(seconds_total, 60.0)
	return "%d:%05.2f" % [minutes, seconds]


func update_combo() -> void:
	if manager == null:
		return

	var combo := manager.combo
	combo_bar.value = manager.combo_time_ratio()

	if combo == last_combo:
		return

	if combo >= 2:
		combo_block.visible = true
		combo_label.text = "x%d" % combo
		if combo_tween:
			combo_tween.kill()
		combo_block.pivot_offset = combo_block.size / 2.0
		combo_block.scale = Vector2(1.3, 1.3)
		combo_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		combo_tween.tween_property(combo_block, "scale", Vector2.ONE, 0.25)
	else:
		combo_block.visible = false
	last_combo = combo


func update_feedback(delta: float, speed: float) -> void:
	var target := 1.0
	if manager:
		target = manager.feedback
	else:
		target = lerpf(1.0, 11.0, clampf(speed / feedback_full_speed, 0.0, 1.0))

	feedback = lerpf(feedback, target, 1.0 - exp(-feedback_smoothing * delta))

	for i in segments.size():
		var fill := clampf(feedback - float(i), 0.0, 1.0)
		segments[i].color = dim_segment_color.lerp(segment_color(i), fill)

	var at_eleven := feedback >= overdrive_threshold
	var left_eleven := feedback < overdrive_threshold - 0.6
	if at_eleven and not overdrive_active:
		set_overdrive(true)
	elif left_eleven and overdrive_active:
		set_overdrive(false)


func segment_color(index: int) -> Color:
	if index == segments.size() - 1:
		return red
	var amount := float(index) / maxf(float(segments.size() - 2), 1.0)
	return Color.from_hsv(lerpf(0.14, 0.04, amount), 0.95, 1.0)


func set_overdrive(is_active: bool) -> void:
	overdrive_active = is_active

	if glow_tween:
		glow_tween.kill()
	glow_tween = create_tween().set_trans(Tween.TRANS_SINE)
	glow_tween.tween_property(self, "overdrive_glow", 1.0 if is_active else 0.0, 0.4)

	tv_frame_material.set_shader_parameter("edge_color", red if is_active else yellow)

	if is_active:
		show_callout("CRANKED TO 11", red)
		react_tv(6.0, 0.4)
	overdrive_changed.emit(is_active)


func _on_charge_changed(amount: float) -> void:
	var was_charging := charge_amount > 0.0
	charge_amount = amount
	charge_bar.value = amount

	var tint := cream.lerp(yellow, clampf(amount * 2.0, 0.0, 1.0)).lerp(red, clampf(amount * 2.0 - 1.0, 0.0, 1.0))
	charge_bar.modulate = tint

	if amount > 0.0 and not was_charging:
		fade_charge_bar(1.0, 0.1)
	elif amount <= 0.0 and was_charging:
		fade_charge_bar(0.0, 0.2)


func fade_charge_bar(target_alpha: float, duration: float) -> void:
	if charge_tween:
		charge_tween.kill()
	charge_tween = create_tween()
	charge_tween.tween_property(charge_block, "modulate:a", target_alpha, duration)


func _on_collectibles_changed(collected: int, total: int) -> void:
	scrap_label.text = "SCRAP %d/%d" % [collected, total]
	if collected == 0:
		return

	if scrap_tween:
		scrap_tween.kill()
	scrap_label.modulate.a = 1.0
	scrap_tween = create_tween()
	scrap_tween.tween_interval(2.0)
	scrap_tween.tween_property(scrap_label, "modulate:a", 0.0, 0.5)


func update_shaders(delta: float, speed: float) -> void:
	var wanted := clampf(inverse_lerp(player.fast_speed, player.insane_speed, speed), 0.0, 1.0)
	if overdrive_active:
		wanted = maxf(wanted, 0.7)
	if not show_speed_lines:
		wanted = 0.0
	speed_lines_level = lerpf(speed_lines_level, wanted, 1.0 - exp(-6.0 * delta))
	speed_lines_material.set_shader_parameter("intensity", speed_lines_level)
	speed_lines_material.set_shader_parameter("direction", last_direction)

	var glow_color := red if overdrive_active else cream
	edge_glow_material.set_shader_parameter("glow_color", glow_color)
	edge_glow_material.set_shader_parameter("intensity", maxf(overdrive_glow * 0.8, edge_flash))

	tv_screen_material.set_shader_parameter("static_amount", 0.08 + tv_static)


func _on_action_scored(label: String, points: int) -> void:
	if show_action_callouts:
		show_callout("%s +%d" % [label, points], yellow)


func _on_speed_tier_changed(tier: int) -> void:
	if not overdrive_active:
		var tier_color := cream
		if tier == 1:
			tier_color = yellow
		elif tier == 2:
			tier_color = red
		tv_frame_material.set_shader_parameter("edge_color", tier_color)
	react_tv(5.0, 0.0)


func _on_wall_bounced(impact_speed: float, _direction: float) -> void:
	flash_edges(clampf(impact_speed / 2000.0, 0.3, 0.7))
	react_tv(8.0, 0.0)


func _on_player_died() -> void:
	flash_edges(0.8)
	react_tv(12.0, 1.0)


func _on_level_completed(_results: Dictionary) -> void:
	show_callout("LEVEL CLEAR", yellow)


func flash_edges(strength: float) -> void:
	if flash_tween:
		flash_tween.kill()
	edge_flash = strength
	flash_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	flash_tween.tween_property(self, "edge_flash", 0.0, 0.4)
