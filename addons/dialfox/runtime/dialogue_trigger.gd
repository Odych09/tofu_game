@tool
class_name DialogueTrigger
extends Node

signal started
signal finished

@export_multiline var text: String = "Fenn: Hi!\nFenn (happy): This was easy to make."
@export var dialogue: DialogueScript
@export var start_label: String = ""
@export var once: bool = true
@export var player_group: StringName = &"player"
@export var interact_action: StringName = &""

var _used: bool = false
var _inside: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var parent := get_parent()
	if parent and parent.has_signal("body_entered"):
		parent.body_entered.connect(_on_body_entered)
		if parent.has_signal("body_exited"):
			parent.body_exited.connect(_on_body_exited)
	set_process_unhandled_input(interact_action != &"")


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group(player_group):
		return
	_inside = true
	if interact_action == &"":
		trigger()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group(player_group):
		_inside = false


func _unhandled_input(event: InputEvent) -> void:
	if _inside and interact_action != &"" and event.is_action_pressed(interact_action):
		get_viewport().set_input_as_handled()
		trigger()


func trigger() -> void:
	var dm := get_node_or_null("/root/DialFox")
	if dm == null:
		push_error("DialogueTrigger: add dialogue_manager.gd as an Autoload named 'DialFox'.")
		return
	if (once and _used) or dm.is_active:
		return
	var source: Variant = dialogue if dialogue else text
	if dm.start(source, start_label):
		_used = true
		started.emit()
		dm.dialogue_finished.connect(func(): finished.emit(), CONNECT_ONE_SHOT)
