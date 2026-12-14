
extends Node2D
class_name BarrelBossLevel
## Auto-scrolling arena. The boss hovers ahead of the player and throws barrels back at them.
## The ground is generated from small chunks using the LAB tileset.

enum Style {
	LAB,
	SEWER,
	CITY,
}

const CELL := 64.0
const FLOOR_ROW := 14
const DEPTH := 8
const FLOOR_Y := FLOOR_ROW * CELL
const DIRS := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

@export var scroll_speeds: Array[float] = [560.0, 660.0, 780.0]
@export var intro_time := 3.0
@export var boss_offset := Vector2(500.0, -370.0)
@export var player_right_limit := 300.0
@export var random_seed := 0

@onready var player: CharacterBody2D = $Player
@onready var manager: LevelManager = $LevelManager
@onready var camera: Camera2D = $ArenaCamera
@onready var boss: LabBoss = $Boss
@onready var barrels: Node2D = $Barrels
@onready var ui: BossUi = $BossUi
@onready var lab_layer: TileMapLayer = $Tiles/Lab
@onready var sewer_layer: TileMapLayer = $Tiles/Sewer
@onready var city_layer: TileMapLayer = $Tiles/City

var rng := RandomNumberGenerator.new()
var autotile: Dictionary
var solid := {}
var chunks: Array[Dictionary] = []
var next_cell := -12
var last_kind := ""
var last_theme := -1
var chunks_made := 0

var camera_x := 0.0
var scroll_speed := 0.0
var running := false
var finishing := false
var elapsed := 0.0


func _ready() -> void:
	if random_seed != 0:
		rng.seed = random_seed
	else:
		rng.randomize()

	autotile = JSON.parse_string(FileAccess.get_file_as_string("res://resources/sewer_autotile.json"))

	player.camera.enabled = false
	camera.make_current()
	camera.global_position = Vector2(camera_x, FLOOR_Y - 190.0)

	boss.arena = self
	boss.player = player
	boss.health_changed.connect(ui.set_health)
	boss.phase_changed.connect(on_phase_changed)
	boss.defeated.connect(on_boss_defeated)
	manager.player_died.connect(on_player_died)

	while next_cell * CELL < 3200.0:
		generate_chunk()

	paint_ready_chunks()

	player.global_position = Vector2(0.0, FLOOR_Y - 4.0)
	manager.checkpoint_position = player.global_position
	boss.animation_player.play(&"enter")
	boss.animation_player.queue(&"idle")
	ui.show_banner("PUNCH THE BARRELS BACK!")
	get_tree().create_timer(intro_time, false).timeout.connect(begin_fight)


func begin_fight() -> void:
	running = true
	scroll_speed = scroll_speeds[0]
	boss.start_fight()


func _physics_process(delta: float) -> void:
	elapsed += delta

	if running:
		var target_speed := scroll_speeds[boss.phase - 1]
		scroll_speed = lerpf(scroll_speed, target_speed, minf(delta, 1.0))
	elif finishing:
		scroll_speed = lerpf(scroll_speed, 0.0, minf(delta * 1.5, 1.0))

	camera_x += scroll_speed * delta

	camera.global_position.x = camera_x
	var shake_strength: float = player.camera.shake_strength
	var kick: Vector2 = player.camera.kick_offset
	camera.offset = kick + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength

	boss.global_position = Vector2(
		camera_x + boss_offset.x,
		FLOOR_Y + boss_offset.y + sin(elapsed * 1.6) * 18.0
	)

	keep_ground_ahead()
	keep_player_in_view()

	if not manager.is_dead:
		manager.checkpoint_position = safe_respawn_point()


func keep_ground_ahead() -> void:
	while next_cell * CELL < camera_x + 3200.0:
		generate_chunk()

	paint_ready_chunks()

	while chunks.size() > 3 and chunks[0].x1 * CELL < camera_x - 1700.0:
		remove_chunk(chunks.pop_front())


func keep_player_in_view() -> void:
	if finishing or manager.is_dead:
		return

	var limit := camera_x + player_right_limit

	if player.global_position.x > limit:
		player.global_position.x = limit
		player.velocity.x = minf(player.velocity.x, scroll_speed)

	if running and player.global_position.x < camera_x - 930.0:
		manager.kill_player()


func floor_y_at(world_x: float) -> float:
	var query := PhysicsRayQueryParameters2D.create(
		Vector2(world_x, FLOOR_Y - 160.0),
		Vector2(world_x, FLOOR_Y + 700.0),
		1
	)

	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.position.y if not hit.is_empty() else INF


func safe_respawn_point() -> Vector2:
	var start_x := camera_x - 300.0

	for step in 12:
		var floor_y := floor_y_at(start_x + step * CELL)

		if floor_y != INF:
			return Vector2(start_x + step * CELL, floor_y - 4.0)

	return Vector2(start_x, FLOOR_Y - 4.0)


func on_player_died() -> void:
	for child in barrels.get_children():
		var barrel := child as BossBarrel

		if barrel and barrel.state != BossBarrel.State.RETURNING:
			barrel.pop()


func on_boss_hit() -> void:
	player.camera.shake(12.0)
	player.hit_stop(0.08)
	manager.register_action("BOSS HIT", 500)


func on_phase_changed(new_phase: int) -> void:
	ui.show_banner("PHASE %d" % new_phase)
	player.camera.shake(14.0)


func on_boss_defeated() -> void:
	finishing = true
	running = false
	ui.show_banner("YOU DID IT!")
	player.camera.shake(22.0)

	for child in barrels.get_children():
		var barrel := child as BossBarrel

		if barrel and barrel.state != BossBarrel.State.RETURNING:
			barrel.pop()

	get_tree().create_timer(3.4, false).timeout.connect(_play_finale)
	$AudioStreamPlayer.stop()


func _play_finale() -> void:
	await CutscenePlayer.play(&"ending")
	manager.complete_level()


# ---------- chunk generation ----------

func chunk_rects(kind: String) -> Array[Rect2i]:
	match kind:
		"pit":
			return [
				Rect2i(0, 0, 6, DEPTH),
				Rect2i(12, 0, 6, DEPTH)
			]

		"double_pit":
			return [
				Rect2i(0, 0, 5, DEPTH),
				Rect2i(11, 0, 5, DEPTH),
				Rect2i(22, 0, 6, DEPTH)
			]

		"steps":
			return [
				Rect2i(0, 0, 5, DEPTH),
				Rect2i(5, -1, 4, DEPTH + 1),
				Rect2i(9, -2, 4, DEPTH + 2),
				Rect2i(13, -1, 3, DEPTH + 1),
				Rect2i(16, 0, 4, DEPTH)
			]

		"ceiling":
			return [
				Rect2i(0, 0, 18, DEPTH),
				Rect2i(4, -9, 10, 6)
			]

		"pillars":
			return [
				Rect2i(0, 0, 18, DEPTH),
				Rect2i(5, -1, 1, 1),
				Rect2i(11, -1, 1, 1)
			]

		"platforms":
			return [
				Rect2i(0, 0, 4, DEPTH),
				Rect2i(12, 0, 4, DEPTH),
				Rect2i(5, -3, 3, 1),
				Rect2i(9, -4, 3, 1)
			]

	return [Rect2i(0, 0, 16, DEPTH)]


func pick_kind() -> String:
	if chunks_made < 2:
		return "flat"

	var easy := ["flat", "steps", "pillars", "flat"]
	var middle := easy + ["pit", "ceiling", "platforms"]
	var hard := middle + ["double_pit", "pit"]

	var pool := easy

	if boss.phase == 2:
		pool = middle
	elif boss.phase >= 3:
		pool = hard

	var kind: String = pool[rng.randi() % pool.size()]

	if kind in ["pit", "double_pit", "platforms"] and last_kind in ["pit", "double_pit", "platforms"]:
		kind = "flat"

	return kind


func pick_theme() -> int:
	var theme := rng.randi() % 3

	if theme == last_theme and rng.randf() < 0.5:
		theme = (theme + 1) % 3

	return theme


func generate_chunk() -> void:
	var kind := pick_kind()
	var theme := Style.LAB
	var width := 0
	var cells: Array[Vector2i] = []

	for rect in chunk_rects(kind):
		width = maxi(width, rect.end.x)

		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var cell := Vector2i(next_cell + x, FLOOR_ROW + y)
				solid[cell] = theme
				cells.append(cell)

	chunks.append({
		"x0": next_cell,
		"x1": next_cell + width,
		"cells": cells,
		"painted": false
	})

	next_cell += width
	last_kind = kind
	last_theme = theme
	chunks_made += 1


## A chunk is painted once the chunk after it exists, so edge tiles know their neighbours.
func paint_ready_chunks() -> void:
	for index in chunks.size() - 1:
		var chunk := chunks[index]

		if chunk.painted:
			continue

		chunk.painted = true

		for cell in chunk.cells:
			paint_cell(cell)


func remove_chunk(chunk: Dictionary) -> void:
	for cell in chunk.cells:
		lab_layer.erase_cell(cell)
		sewer_layer.erase_cell(cell)
		city_layer.erase_cell(cell)
		solid.erase(cell)


func paint_cell(cell: Vector2i) -> void:
	lab_layer.set_cell(cell, 0, lab_tile(cell))


func cell_hash(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663))


func lab_tile(cell: Vector2i) -> Vector2i:
	var above := solid.has(cell + Vector2i.UP)
	var below := solid.has(cell + Vector2i.DOWN)
	var left := solid.has(cell + Vector2i.LEFT)
	var right := solid.has(cell + Vector2i.RIGHT)
	var h := cell_hash(cell)
	var variant := 1 + h % 2

	if not above and not below:
		if not left and not right:
			return Vector2i(3, 3)
		return Vector2i(0 if not left else (2 if not right else 1), 3)

	if not above:
		if not left and not right:
			return Vector2i(5, 0)
		if not left:
			return Vector2i(0, 0)
		if not right:
			return Vector2i(3, 0)
		return Vector2i(4 if h % 9 == 0 else variant, 0)

	if not below:
		if not left and not right:
			return Vector2i(4, 2)
		if not left:
			return Vector2i(0, 2)
		if not right:
			return Vector2i(3, 2)
		return Vector2i(variant, 2)

	if not left and not right:
		return Vector2i(6, 1)
	if not left:
		return Vector2i(0, 1)
	if not right:
		return Vector2i(3, 1)
	if h % 29 == 0:
		return Vector2i(5, 1)
	if h % 19 == 0:
		return Vector2i(4, 1)

	return Vector2i(variant, 1)


func city_tile(cell: Vector2i) -> Vector2i:
	var column := 8 + posmod(cell.x * 7, 3)

	if not solid.has(cell + Vector2i.LEFT):
		column = 7
	elif not solid.has(cell + Vector2i.RIGHT):
		column = 11

	var row := 2 if not solid.has(cell + Vector2i.UP) else 3 + posmod(cell.y, 4)
	return Vector2i(column, row)


func sewer_tile(cell: Vector2i) -> Vector2i:
	var mask := 0

	for i in 8:
		if solid.has(cell + DIRS[i]):
			mask |= (1 << i)

	var roll_seed := cell_hash(cell)

	if mask == 255:
		return Vector2i(5, 3)

	var options := outlined_options(str(mask))

	if options.is_empty():
		var best_distance := 99

		for known in autotile:
			var candidate := outlined_options(known)

			if candidate.is_empty():
				continue

			var distance := 0
			var diff := int(known) ^ mask

			while diff:
				distance += diff & 1
				diff >>= 1

			if distance < best_distance:
				best_distance = distance
				options = candidate

	var total := 0

	for tile in options:
		total += int(options[tile])

	var roll := roll_seed % total

	for tile in options:
		roll -= int(options[tile])

		if roll < 0:
			var parts: PackedStringArray = tile.split(",")
			return Vector2i(int(parts[0]), int(parts[1]))

	return Vector2i(5, 3)


func outlined_options(key: String) -> Dictionary:
	var result := {}

	if not autotile.has(key):
		return result

	var options: Dictionary = autotile[key]

	for tile in options:
		if tile != "5,3":
			result[tile] = options[tile]

	return result
