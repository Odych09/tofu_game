class_name SlotReel
extends Control

signal stopped

const CELL_HEIGHT := 150.0
const FIRST_FIXED_COUNT := 3
const TARGET_INDEX := 21
const SETTLE_PIXELS := 14.0

@onready var strip: Control = $Strip

var config: SlotConfig
var cells: Array[TextureRect] = []
var visible_ids: Array[StringName] = []


func setup(slot_config: SlotConfig) -> void:
	config = slot_config
	for child in strip.get_children():
		cells.append(child as TextureRect)
	for index in FIRST_FIXED_COUNT:
		visible_ids.append(config.random_symbol_id())
		cells[index].texture = config.texture_for(visible_ids[index])


func spin_to(middle_id: StringName, duration: float) -> void:
	var final_ids: Array[StringName] = [config.random_symbol_id(), middle_id, config.random_symbol_id()]
	for index in cells.size():
		if index < FIRST_FIXED_COUNT:
			cells[index].texture = config.texture_for(visible_ids[index])
		else:
			cells[index].texture = config.texture_for(config.random_symbol_id())
	for index in 3:
		cells[TARGET_INDEX - 1 + index].texture = config.texture_for(final_ids[index])
	strip.position.y = 0.0
	var end_y := -(TARGET_INDEX - 1) * CELL_HEIGHT
	var tween := create_tween()
	tween.tween_property(strip, "position:y", end_y, duration).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tween.tween_property(strip, "position:y", end_y - SETTLE_PIXELS, 0.07)
	tween.tween_property(strip, "position:y", end_y, 0.1)
	await tween.finished
	visible_ids = final_ids
	for index in 3:
		cells[index].texture = config.texture_for(final_ids[index])
	strip.position.y = 0.0
	stopped.emit()
