extends Node
class_name LevelManager

signal score_changed(score: int)
signal action_scored(label: String, points: int)
signal rank_changed(rank: String)
signal collectibles_changed(collected: int, total: int)
signal checkpoint_reached
signal player_died
signal level_completed(results: Dictionary)

@export var level_name := "LEVEL 1"
@export var player_path: NodePath
@export var spawn_point_path: NodePath
@export_file("*.tscn") var next_level_path := ""
@export_file("*.tscn") var main_menu_path := Game.MAIN_MENU_PATH
@export var fall_death_y := 4000.0
@export var respawn_delay := 0.6

@export_group("Scoring")
@export var par_time := 60.0
@export var time_bonus_per_second := 50
@export var combo_window := 3.0
@export var combo_bonus := 0.1
@export var wall_bounce_points := 100
@export var zipline_points := 150
@export var insane_speed_points := 200
@export var fast_points_per_second := 20.0
@export var insane_points_per_second := 60.0

@export_group("Ranks")
@export var rank_names: Array[String] = ["D", "C", "B", "A", "S", "11"]
@export var rank_scores: Array[int] = [0, 1500, 4000, 8000, 13000, 20000]

@export_group("Feedback Meter")
@export var feedback_full_speed := 2500.0

@export_group("Level Settings")
@export var is_cutscene := false

var player

var score := 0
var combo := 0
var combo_timer := 0.0
var elapsed_time := 0.0
var deaths := 0
var collected := 0
var total_collectibles := 0
var smashed := 0
var feedback := 1.0

var spawn_position := Vector2.ZERO
var checkpoint_position := Vector2.ZERO
var is_dead := false
var is_level_over := false
var current_rank := ""

var passive_points := 0.0


func _ready() -> void:
	add_to_group("level_manager")
	setup.call_deferred()


func setup() -> void:
	if not player_path.is_empty():
		player = get_node_or_null(player_path)
	if player == null:
		for node in get_tree().root.find_children("*", "CharacterBody2D", true, false):
			if LevelUtils.is_player(node):
				player = node
				break
	if player == null:
		push_warning("LevelManager: no player found. Set player_path.")
		return

	player.add_to_group("player")
	LevelUtils.attach_punch(player)
	player.wall_bounced.connect(_on_wall_bounced)
	player.zipline_grabbed.connect(_on_zipline_grabbed)
	player.speed_tier_changed.connect(_on_speed_tier_changed)

	var spawn_marker := get_node_or_null(spawn_point_path) as Node2D
	if spawn_marker != null:
		spawn_position = spawn_marker.global_position
		player.teleport_to(spawn_position)
	else:
		spawn_position = player.global_position
	checkpoint_position = spawn_position

	total_collectibles = get_tree().get_nodes_in_group("collectible").size()
	current_rank = rank_for_score(0)
	collectibles_changed.emit(collected, total_collectibles)
	score_changed.emit(score)
	rank_changed.emit(current_rank)


func _process(delta: float) -> void:
	if player == null or is_level_over:
		return

	if not is_dead:
		elapsed_time += delta
		update_combo(delta)
		update_passive_points(delta)
		update_feedback()

		if player.global_position.y > fall_death_y:
			kill_player()


func register_action(label: String, points: int) -> void:
	if is_level_over:
		return

	combo += 1
	combo_timer = combo_window

	var multiplier := 1.0 + float(combo - 1) * combo_bonus
	var gained := int(round(float(points) * multiplier))
	add_points(gained)
	action_scored.emit(label, gained)


func add_points(points: int) -> void:
	score += points
	score_changed.emit(score)

	var new_rank := rank_for_score(score)
	if new_rank != current_rank:
		current_rank = new_rank
		rank_changed.emit(current_rank)


func update_combo(delta: float) -> void:
	if combo <= 0:
		return
	combo_timer -= delta
	if combo_timer <= 0.0:
		combo = 0


func combo_time_ratio() -> float:
	return clampf(combo_timer / combo_window, 0.0, 1.0)


func update_passive_points(delta: float) -> void:
	var speed := absf(player.velocity.x)
	if speed >= player.insane_speed:
		passive_points += insane_points_per_second * delta
	elif speed >= player.fast_speed:
		passive_points += fast_points_per_second * delta

	if passive_points >= 1.0:
		add_points(int(passive_points))
		passive_points -= floorf(passive_points)


func update_feedback() -> void:
	var speed_part := clampf(absf(player.velocity.x) / feedback_full_speed, 0.0, 1.0) * 6.0
	var combo_part := clampf(float(combo) / 10.0, 0.0, 1.0) * 4.0
	feedback = clampf(1.0 + speed_part + combo_part, 1.0, 11.0)


func rank_for_score(value: int) -> String:
	var rank := rank_names[0]
	for i in rank_names.size():
		if value >= rank_scores[i]:
			rank = rank_names[i]
	return rank


func on_scrap_collected(points: int) -> void:
	collected += 1
	collectibles_changed.emit(collected, total_collectibles)
	register_action("SCRAP", points)


func on_object_smashed(points: int) -> void:
	smashed += 1
	register_action("SMASH", points)


func set_checkpoint(new_position: Vector2) -> void:
	if new_position == checkpoint_position:
		return
	checkpoint_position = new_position
	checkpoint_reached.emit()


func kill_player() -> void:
	if is_dead or is_level_over or player == null:
		return

	is_dead = true
	if not Cheats.is_active(&"override"):
		deaths += 1
		combo = 0
	player_died.emit()

	player.set_physics_process(false)
	player.play_effect(&"hurt")
	player.camera.shake(14.0)

	await get_tree().create_timer(respawn_delay, false).timeout
	if not is_inside_tree():
		return

	if player.state != 0:
		player.stand_up()
	player.teleport_to(checkpoint_position)
	player.set_physics_process(true)
	is_dead = false
	flash_respawn()


func flash_respawn() -> void:
	player.modulate = Color(3.0, 3.0, 3.0, 0.0)
	create_tween().tween_property(player, "modulate", Color.WHITE, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		kill_player()


func get_next_level_path() -> String:
	if next_level_path != "":
		return next_level_path
	return Game.LEVELS.next_level_path(get_tree().current_scene.scene_file_path)


func complete_level() -> void:
	if is_level_over:
		return

	is_level_over = true

	if player != null:
		player.set_physics_process(false)


	if is_cutscene:
		var next_path := get_next_level_path()

		if next_path.is_empty():
			push_warning("LevelManager: cutscene has no next level assigned.")
			return

		get_tree().change_scene_to_file(next_path)
		return

	var time_bonus := int(maxf(par_time - elapsed_time, 0.0) * float(time_bonus_per_second))
	var final_score := score + time_bonus

	var results := {
		"level_name": level_name,
		"time": elapsed_time,
		"par_time": par_time,
		"score": score,
		"time_bonus": time_bonus,
		"final_score": final_score,
		"collected": collected,
		"total_collectibles": total_collectibles,
		"smashed": smashed,
		"deaths": deaths,
		"rank": rank_for_score(final_score),
		"has_next_level": get_next_level_path() != "",
	}

	SaveData.record_level(get_tree().current_scene.scene_file_path, results)
	level_completed.emit(results)


func _on_wall_bounced(_impact_speed: float, _direction: float) -> void:
	register_action("WALL BOUNCE", wall_bounce_points)


func _on_zipline_grabbed() -> void:
	register_action("ZIPLINE", zipline_points)


func _on_speed_tier_changed(tier: int) -> void:
	if tier == 2:
		register_action("INSANE SPEED", insane_speed_points)
