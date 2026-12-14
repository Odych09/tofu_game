class_name BattleMenu
extends Control
## FIGHT / ACT / ITEM / MERCY and the lists behind them. It only reports what was picked.

signal command_chosen(command: Dictionary)
signal commands_shown
signal commands_left
signal sound_requested(sound: StringName)

enum State { HIDDEN, COMMANDS, TARGET, LIST }

const COMMAND_KINDS: Array[StringName] = [&"fight", &"act", &"item", &"mercy"]
const NORMAL_COLOR := Color(1.0, 0.55, 0.0)
const SELECTED_COLOR := Color(1.0, 1.0, 0.0)
const HP_BAR_WIDTH := 170.0

var acts: Array[Dictionary] = []
var items: Array[Dictionary] = []
var mercy_options: Array[Dictionary] = []
var enemy_name := "Ravioli"
var enemy_hp_ratio := 1.0
var enemy_spareable := false

var _state := State.HIDDEN
var _command_index := 0
var _pending_kind: StringName = &""
var _entries: Array[Dictionary] = []
var _entry_index := 0

@onready var buttons: Array[Control] = [$Buttons/Fight, $Buttons/Act, $Buttons/Item, $Buttons/Mercy]
@onready var slots: Array[Label] = [$List/Slot0, $List/Slot1, $List/Slot2, $List/Slot3, $List/Slot4, $List/Slot5]
@onready var list: Control = $List
@onready var heart: Sprite2D = $Heart
@onready var target_hp: Control = $List/TargetHp
@onready var target_hp_fill: ColorRect = $List/TargetHp/Fill
@onready var hp_fill: ColorRect = $HpRow/HpFill
@onready var hp_value: Label = $HpRow/HpValue


func _ready() -> void:
	hide_all()


func set_hp(current: int, maximum: int) -> void:
	hp_fill.size.x = HP_BAR_WIDTH * float(current) / float(maximum)
	hp_value.text = "%d / %d" % [current, maximum]


func choose() -> Dictionary:
	_enter_commands()
	return await command_chosen


func interrupt() -> void:
	if _state != State.HIDDEN:
		_finish({"kind": &"interrupt"})


func hide_all() -> void:
	_state = State.HIDDEN
	list.hide()
	heart.hide()
	_refresh_buttons()


func _enter_commands() -> void:
	_state = State.COMMANDS
	list.hide()
	heart.show()
	_refresh_buttons()
	commands_shown.emit()


func _input(event: InputEvent) -> void:
	if _state == State.HIDDEN:
		return
	if event.is_action_pressed(&"battle_confirm"):
		_confirm()
	elif event.is_action_pressed(&"battle_cancel"):
		_go_back()
	else:
		_move_cursor(event)


func _move_cursor(event: InputEvent) -> void:
	var step := Vector2i.ZERO
	if event.is_action_pressed(&"battle_left"):
		step = Vector2i.LEFT
	elif event.is_action_pressed(&"battle_right"):
		step = Vector2i.RIGHT
	elif event.is_action_pressed(&"battle_up"):
		step = Vector2i.UP
	elif event.is_action_pressed(&"battle_down"):
		step = Vector2i.DOWN
	if step == Vector2i.ZERO:
		return
	if _state == State.COMMANDS and step.y == 0:
		_command_index = posmod(_command_index + step.x, buttons.size())
		_refresh_buttons()
		sound_requested.emit(&"menu_move")
	elif _state == State.LIST:
		_move_in_list(step)


func _move_in_list(step: Vector2i) -> void:
	var target := _entry_index
	if step.x != 0:
		target += step.x if (_entry_index % 2 == 0) == (step.x > 0) else 0
	else:
		target += step.y * 2
	if target < 0 or target >= _entries.size() or target == _entry_index:
		return
	_entry_index = target
	_place_heart_on_slot()
	sound_requested.emit(&"menu_move")


func _confirm() -> void:
	sound_requested.emit(&"menu_select")
	match _state:
		State.COMMANDS:
			_open_from_command(COMMAND_KINDS[_command_index])
		State.TARGET:
			if _pending_kind == &"fight":
				_finish({"kind": &"fight"})
			else:
				_open_list(acts)
		State.LIST:
			if _entry_index < 0 or _entry_index >= _entries.size():
				push_error("BattleMenu: Cannot confirm a list entry because the selection is out of range.")
				return
			var entry: Dictionary = _entries[_entry_index]
			if not entry.has("id"):
				push_error("BattleMenu: Selected list entry is missing its 'id': %s" % [entry])
				return
			_finish({"kind": _pending_kind, "id": entry["id"]})


func _open_from_command(kind: StringName) -> void:
	_pending_kind = kind
	match kind:
		&"fight", &"act":
			_open_target()
		&"item":
			if items.is_empty():
				return
			_open_list(items)
		&"mercy":
			_open_list(mercy_options)


func _open_target() -> void:
	commands_left.emit()
	_state = State.TARGET
	# The target row is display-only, not a selectable action with an ID.
	# Keep it out of _entries so it can never be confirmed as a list item.
	_entries.clear()
	_entry_index = 0
	_set_slot_texts([{"label": enemy_name}])
	slots[0].modulate = SELECTED_COLOR if enemy_spareable else Color.WHITE
	target_hp.show()
	target_hp_fill.size.x = HP_BAR_WIDTH * enemy_hp_ratio
	list.show()
	_place_heart_on_slot()


func _open_list(entries: Array[Dictionary]) -> void:
	if _state == State.COMMANDS:
		commands_left.emit()
	_state = State.LIST
	_entries = entries
	_entry_index = 0
	_set_slot_texts(entries)
	target_hp.hide()
	list.show()
	_place_heart_on_slot()


func _go_back() -> void:
	match _state:
		State.TARGET:
			_enter_commands()
			sound_requested.emit(&"menu_back")
		State.LIST:
			if _pending_kind == &"act":
				_open_target()
			else:
				_enter_commands()
			sound_requested.emit(&"menu_back")


func _finish(command: Dictionary) -> void:
	if _state == State.COMMANDS:
		commands_left.emit()
	hide_all()
	command_chosen.emit(command)


func _set_slot_texts(entries: Array) -> void:
	# Only draw the labels here. _open_list() owns _entries; target display
	# rows intentionally do not have action IDs.
	for i in slots.size():
		slots[i].visible = i < entries.size()
		slots[i].modulate = Color.WHITE
		if i < entries.size():
			slots[i].text = "* " + String(entries[i]["label"])


func _place_heart_on_slot() -> void:
	heart.global_position = slots[_entry_index].global_position + Vector2(-28, 28)


func _refresh_buttons() -> void:
	for i in buttons.size():
		var selected := _state == State.COMMANDS and i == _command_index
		buttons[i].modulate = SELECTED_COLOR if selected else NORMAL_COLOR
		buttons[i].get_node("Icon").visible = not selected
		if selected:
			heart.global_position = buttons[i].global_position + Vector2(36, 36)
