extends TvPage

const ROW_SCENE := preload("res://Scenes/menu/parts/cheat_row.tscn")
const GOOD_COLOR := Color(0.45, 1.0, 0.5)
const BAD_COLOR := Color(1.0, 0.4, 0.35)

@onready var code_edit: LineEdit = %CodeEdit
@onready var status_label: Label = %StatusLabel
@onready var count_label: Label = %CountLabel
@onready var row_list: VBoxContainer = %RowList


func _ready() -> void:
	code_edit.text_submitted.connect(submit_code)
	code_edit.gui_input.connect(on_edit_input)


func refresh() -> void:
	status_label.text = ""
	rebuild_rows()


func focus_first() -> void:
	code_edit.grab_focus()


func rebuild_rows() -> void:
	for child in row_list.get_children():
		child.free()
	for data in Cheats.all_cheats():
		var row := ROW_SCENE.instantiate() as CheatRow
		row_list.add_child(row)
		row.setup(data)
		row.pressed.connect(on_row_pressed.bind(row))
	count_label.text = "%d / %d CODES FOUND" % [Cheats.unlocked_count(), Cheats.all_cheats().size()]


func submit_code(text: String) -> void:
	if text.strip_edges() == "":
		return
	code_edit.clear()
	match Cheats.enter_code(text):
		Cheats.CodeResult.UNLOCKED:
			UiSounds.play_success()
			show_status("CODE ACCEPTED!  %s" % Cheats.last_entered.title, GOOD_COLOR)
		Cheats.CodeResult.ALREADY_UNLOCKED:
			UiSounds.play_confirm()
			show_status("YOU ALREADY HAVE %s" % Cheats.last_entered.title, Color.WHITE)
		Cheats.CodeResult.WRONG:
			UiSounds.play_error()
			show_status("WRONG CODE", BAD_COLOR)
			shake_entry()
	rebuild_rows()


func show_status(text: String, color: Color) -> void:
	status_label.text = text
	status_label.modulate = color


func shake_entry() -> void:
	var rest_x := code_edit.position.x
	var tween := create_tween()
	for offset in [-16.0, 16.0, -10.0, 10.0, 0.0]:
		tween.tween_property(code_edit, "position:x", rest_x + offset, 0.04)


func on_row_pressed(row: CheatRow) -> void:
	var data := row.cheat
	if not Cheats.is_unlocked(data.id) or data.kind == CheatData.Kind.ONE_SHOT:
		UiSounds.play_error()
		return
	Cheats.set_active(data.id, not Cheats.is_active(data.id))
	row.setup(data)


func on_edit_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		code_edit.accept_event()
		UiSounds.play_back()
		back_requested.emit()
