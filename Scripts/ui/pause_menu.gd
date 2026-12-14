extends CanvasLayer

@onready var root: Control = $Root
@onready var card: Control = $Root/Card
@onready var resume_button: Button = $Root/Card/Margin/Box/ResumeButton
@onready var restart_button: Button = $Root/Card/Margin/Box/RestartButton
@onready var menu_button: Button = $Root/Card/Margin/Box/MenuButton

var pause_tween: Tween
var card_rest_position := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	resume_button.pressed.connect(close)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return

	if DialFox.is_active:
		return

	var manager := LevelUtils.get_manager(get_tree())
	if manager and manager.is_level_over:
		return

	if root.visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


func open() -> void:
	get_tree().paused = true
	root.visible = true
	resume_button.grab_focus()

	if pause_tween and pause_tween.is_running():
		pause_tween.kill()
		card.position = card_rest_position
	await get_tree().process_frame
	if not root.visible:
		return
	card_rest_position = card.position

	if pause_tween:
		pause_tween.kill()
	card.position = card_rest_position + Vector2(0.0, -60.0)
	pause_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pause_tween.tween_property(card, "position", card_rest_position, 0.25)


func close() -> void:
	root.visible = false
	get_tree().paused = false


func _on_restart_pressed() -> void:
	get_tree().paused = false
	ScreenWipe.go_to(get_tree(), get_tree().current_scene.scene_file_path)


func _on_menu_pressed() -> void:
	get_tree().paused = false
	var manager := LevelUtils.get_manager(get_tree())
	var menu_path := Game.MAIN_MENU_PATH
	if manager:
		menu_path = manager.main_menu_path
	ScreenWipe.go_to(get_tree(), menu_path)
