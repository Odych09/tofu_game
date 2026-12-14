extends RavioliAttack
## The floor is a grid of mousetraps. Cheese heals you, but it is always sitting on a trap.

const COLUMNS := 6
const ROWS := 3
const TRAP_DAMAGE := 5
const CHEESE_HEAL := 3

# [beat, [cells as Vector2i(column, row)], warning beats, cheese cell or null]
var _plan: Array = []


func _ready() -> void:
	box_size = Vector2(720, 330)
	_plan = [
		[0.0, [Vector2i(0, 0), Vector2i(5, 2), Vector2i(1, 2)], 2.0, null],
		[2.0, [Vector2i(0, 1), Vector2i(2, 2), Vector2i(5, 1)], 2.0, Vector2i(5, 1)],
		[5.0, _column(0) + _column(1) + _column(3), 1.5, null],
		[6.0, _column(4) + _column(5), 1.5, null],
		[9.0, _row(0) + _row(2), 1.5, null],
		[11.0, _row(1) + _row(2), 1.5, Vector2i(0, 0)],
		[13.0, _row(0) + _row(1), 1.5, null],
		[14.0, _checkerboard(), 1.5, null],
	]


func run() -> void:
	for step in _plan:
		await at_beat(step[0])
		if battle.aborted:
			return
		_set_traps(step[1], step[2])
		if step[3] != null:
			_place_cheese(step[3], step[2])
	await at_beat(16.0)


func _cell_rect(cell: Vector2i) -> Rect2:
	var inner := arena()
	var cell_size := Vector2(inner.size.x / COLUMNS, inner.size.y / ROWS)
	return Rect2(inner.position + Vector2(cell.x * cell_size.x, cell.y * cell_size.y), cell_size)


func _set_traps(cells: Array, warn_beats: float) -> void:
	battle.sfx.play(&"warning")
	for cell in cells:
		var rect := _cell_rect(cell).grow(-6)
		var trap := make_hazard(rect.get_center(), rect.size, warn_beats)
		trap.damage = TRAP_DAMAGE
		trap.warning_texture = TEX_TRAP_OPEN
		trap.active_texture = TEX_TRAP_SNAP
		trap.active_time = 0.3
		get_tree().create_timer(warn_beats * BEAT).timeout.connect(battle.sfx.play.bind(&"trap_snap"))


func _place_cheese(cell: Vector2i, warn_beats: float) -> void:
	var cheese := make_bullet(TEX_CHEESE, 0)
	cheese.heal = CHEESE_HEAL
	cheese.set_circle_hitbox(18.0)
	cheese.despawn_rect = Rect2()
	cheese.launch(_cell_rect(cell).get_center(), Vector2.ZERO)
	get_tree().create_timer(warn_beats * BEAT).timeout.connect(cheese.queue_free)


func _column(index: int) -> Array:
	var cells := []
	for row in ROWS:
		cells.append(Vector2i(index, row))
	return cells


func _row(index: int) -> Array:
	var cells := []
	for column in COLUMNS:
		cells.append(Vector2i(column, index))
	return cells


func _checkerboard() -> Array:
	var cells := []
	for column in COLUMNS:
		for row in ROWS:
			if (column + row) % 2 == 0:
				cells.append(Vector2i(column, row))
	return cells
