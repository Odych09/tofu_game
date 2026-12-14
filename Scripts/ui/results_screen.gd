extends CanvasLayer

@onready var root: Control = $Root
@onready var dim: ColorRect = $Root/Dim
@onready var card: Control = $Root/Card
@onready var title_label: Label = $Root/Card/Margin/Box/TitleLabel
@onready var rows: VBoxContainer = $Root/Card/Margin/Box/Rows
@onready var time_value: Label = $Root/Card/Margin/Box/Rows/TimeRow/Value
@onready var score_value: Label = $Root/Card/Margin/Box/Rows/ScoreRow/Value
@onready var bonus_value: Label = $Root/Card/Margin/Box/Rows/BonusRow/Value
@onready var scrap_value: Label = $Root/Card/Margin/Box/Rows/ScrapRow/Value
@onready var smash_value: Label = $Root/Card/Margin/Box/Rows/SmashRow/Value
@onready var death_value: Label = $Root/Card/Margin/Box/Rows/DeathRow/Value
@onready var final_value: Label = $Root/Card/Margin/Box/FinalRow/Value
@onready var rank_disc: ColorRect = $Root/RankBadge/Disc
@onready var rank_badge: Control = $Root/RankBadge
@onready var rank_label: Label = $Root/RankBadge/RankLabel
@onready var buttons: HBoxContainer = $Root/Card/Margin/Box/Buttons
@onready var next_button: Button = $Root/Card/Margin/Box/Buttons/NextButton
@onready var retry_button: Button = $Root/Card/Margin/Box/Buttons/RetryButton
@onready var menu_button: Button = $Root/Card/Margin/Box/Buttons/MenuButton

var manager: LevelManager
var results := {}
var card_rest_position := Vector2.ZERO


func _ready() -> void:
	root.visible = false
	next_button.pressed.connect(_on_next_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	connect_to_manager.call_deferred()


func connect_to_manager() -> void:
	manager = LevelUtils.get_manager(get_tree())
	if manager:
		manager.level_completed.connect(show_results)


func show_results(new_results: Dictionary) -> void:
	results = new_results
	title_label.text = str(results["level_name"]) + " CLEAR"
	time_value.text = format_time(results["time"])
	score_value.text = str(results["score"])
	bonus_value.text = "+" + str(results["time_bonus"])
	scrap_value.text = "%d / %d" % [results["collected"], results["total_collectibles"]]
	smash_value.text = str(results["smashed"])
	death_value.text = str(results["deaths"])
	final_value.text = "0"
	next_button.visible = results["has_next_level"]

	rank_label.text = str(results["rank"])
	var light_disc: bool = results["rank"] in ["C", "B", "A"]
	rank_label.add_theme_color_override("font_color", Color(0.1, 0.03, 0.07) if light_disc else Color(1.0, 0.96, 0.85))
	var rank_material := rank_disc.material as ShaderMaterial
	rank_material.set_shader_parameter("fill_color", rank_fill_color(str(results["rank"])))

	play_intro()


func play_intro() -> void:
	root.visible = true
	await get_tree().process_frame
	card_rest_position = card.position

	dim.modulate.a = 0.0
	buttons.modulate.a = 0.0
	rank_badge.modulate.a = 0.0
	for row in rows.get_children():
		row.modulate.a = 0.0
	card.position = card_rest_position + Vector2(0.0, 120.0)
	card.modulate.a = 0.0

	var intro := create_tween()
	intro.set_parallel(true)
	intro.tween_property(dim, "modulate:a", 1.0, 0.3)
	intro.tween_property(card, "modulate:a", 1.0, 0.2)
	intro.tween_property(card, "position", card_rest_position, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var row_tween := create_tween()
	row_tween.tween_interval(0.5)
	for row in rows.get_children():
		row_tween.tween_property(row, "modulate:a", 1.0, 0.12)
		row_tween.tween_interval(0.08)

	row_tween.tween_method(set_final_score, 0.0, float(results["final_score"]), 1.0) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	row_tween.tween_callback(slam_rank)
	row_tween.tween_property(buttons, "modulate:a", 1.0, 0.3)
	row_tween.tween_callback(focus_first_button)


func set_final_score(value: float) -> void:
	final_value.text = str(int(round(value)))


func slam_rank() -> void:
	rank_badge.pivot_offset = rank_badge.size / 2.0
	rank_badge.modulate.a = 1.0
	rank_badge.scale = Vector2(4.0, 4.0)
	rank_badge.rotation = deg_to_rad(-25.0)

	var slam := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slam.tween_property(rank_badge, "scale", Vector2.ONE, 0.3)
	slam.tween_property(rank_badge, "rotation", deg_to_rad(6.0), 0.3)

	var shake := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	card.position = card_rest_position + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
	shake.tween_property(card, "position", card_rest_position, 0.4)


func focus_first_button() -> void:
	if next_button.visible:
		next_button.grab_focus()
	else:
		retry_button.grab_focus()


func rank_fill_color(rank: String) -> Color:
	match rank:
		"D":
			return Color(0.55, 0.45, 0.42)
		"C":
			return Color(1.0, 0.96, 0.85)
		"B":
			return Color(1.0, 0.82, 0.12)
		"A":
			return Color(1.0, 0.45, 0.08)
	return Color(0.9, 0.13, 0.1)


func format_time(seconds_total: float) -> String:
	var minutes := int(seconds_total / 60.0)
	var seconds := fmod(seconds_total, 60.0)
	return "%d:%05.2f" % [minutes, seconds]


func _on_next_pressed() -> void:
	ScreenWipe.go_to(get_tree(), manager.get_next_level_path())


func _on_retry_pressed() -> void:
	ScreenWipe.go_to(get_tree(), get_tree().current_scene.scene_file_path)


func _on_menu_pressed() -> void:
	ScreenWipe.go_to(get_tree(), manager.main_menu_path)
