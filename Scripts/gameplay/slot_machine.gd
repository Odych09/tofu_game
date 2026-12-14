class_name SlotMachine
extends Node2D

const RELEASE_DELAY := 0.25

@onready var interact_zone: InteractZone = $InteractZone
@onready var slot_ui: SlotMachineUi = $SlotMachineUi

var player: CharacterBody2D


func _ready() -> void:
	interact_zone.interacted.connect(open_machine)
	slot_ui.closed.connect(on_closed)


func open_machine(interacting_player: Node2D) -> void:
	player = interacting_player as CharacterBody2D
	LevelUtils.set_player_frozen(player, true)
	slot_ui.open()


func on_closed() -> void:
	await get_tree().create_timer(RELEASE_DELAY).timeout
	LevelUtils.set_player_frozen(player, false)
	interact_zone.refresh_prompt()
