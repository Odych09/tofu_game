class_name SlotMachineUi
extends CanvasLayer

signal closed

const WIN_COLOR := Color(0.45, 1.0, 0.5)
const BIG_WIN_COLOR := Color(1.0, 0.84, 0.12)
const LOSE_COLOR := Color(1.0, 0.45, 0.4)
const LOSE_LINES := ["NO LUCK", "SO CLOSE... NOT", "THE HOUSE SMILES", "SPIN AGAIN", "DON RIBBIT LAUGHS"]

@export var config: SlotConfig
@export var reel_time := 1.2
@export var reel_stagger := 0.5

@onready var reels: Array[SlotReel] = [%ReelLeft, %ReelMiddle, %ReelRight]
@onready var spin_button: Button = %SpinButton
@onready var leave_button: Button = %LeaveButton
@onready var scrap_label: Label = %ScrapLabel
@onready var free_label: Label = %FreeLabel
@onready var cost_label: Label = %CostLabel
@onready var banner_label: Label = %BannerLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var lever_sound: AudioStreamPlayer = $Sounds/Lever
@onready var spin_sound: AudioStreamPlayer = $Sounds/Spin
@onready var reel_stop_sound: AudioStreamPlayer = $Sounds/ReelStop
@onready var lose_sound: AudioStreamPlayer = $Sounds/Lose
@onready var win_sound: AudioStreamPlayer = $Sounds/Win
@onready var big_win_sound: AudioStreamPlayer = $Sounds/BigWin
@onready var coin_sound: AudioStreamPlayer = $Sounds/Coin

var is_open := false
var is_spinning := false


func _ready() -> void:
	visible = false
	for reel in reels:
		reel.setup(config)
		reel.stopped.connect(play_slot.bind(reel_stop_sound))
	spin_button.pressed.connect(spin)
	leave_button.pressed.connect(close)
	DialFox.variable_changed.connect(on_variable_changed)


func open() -> void:
	is_open = true
	visible = true
	banner_label.text = ""
	refresh_labels()
	animation_player.play(&"bulbs")
	spin_button.grab_focus()


func close() -> void:
	if is_spinning:
		return
	is_open = false
	visible = false
	animation_player.stop()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not is_spinning and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		UiSounds.play_back()
		close()


func spin() -> void:
	if is_spinning:
		return
	if not Wallet.use_free_spin() and not Wallet.spend_scrap(current_cost()):
		UiSounds.play_error()
		show_banner("NOT ENOUGH SCRAP", LOSE_COLOR)
		return
	is_spinning = true
	spin_button.disabled = true
	leave_button.disabled = true
	banner_label.text = ""
	refresh_labels()
	var prize := config.roll_prize()
	var middle_ids: Array[StringName] = config.losing_middle_ids()
	if prize:
		middle_ids = [prize.symbol_id, prize.symbol_id, prize.symbol_id]
	animation_player.play(&"pull")
	play_slot(lever_sound)
	play_slot(spin_sound)
	for index in reels.size():
		reels[index].spin_to(middle_ids[index], reel_time + reel_stagger * index)
	await reels[reels.size() - 1].stopped
	spin_sound.stop()
	resolve(prize)


func resolve(prize: SlotPrize) -> void:
	if prize == null:
		show_banner(LOSE_LINES.pick_random(), LOSE_COLOR)
		play_slot(lose_sound)
	else:
		apply_prize(prize)
	is_spinning = false
	spin_button.disabled = false
	leave_button.disabled = false
	spin_button.grab_focus()
	refresh_labels()


func apply_prize(prize: SlotPrize) -> void:
	var banner := prize.banner_text
	match prize.reward:
		SlotPrize.Reward.SCRAP:
			Wallet.add_scrap(prize.amount)
		SlotPrize.Reward.FREE_SPINS:
			Wallet.add_free_spins(prize.amount)
		SlotPrize.Reward.LOSE_SCRAP:
			Wallet.set_scrap(Wallet.scrap() - prize.amount)
		SlotPrize.Reward.ITEM:
			banner = give_item(prize)
	if prize.achievement_id != &"":
		Achievements.unlock(prize.achievement_id)
	var is_loss := prize.reward == SlotPrize.Reward.LOSE_SCRAP
	show_banner(banner, LOSE_COLOR if is_loss else (BIG_WIN_COLOR if prize.is_big_win else WIN_COLOR))
	if is_loss:
		play_slot(lose_sound)
	elif prize.is_big_win:
		play_slot(big_win_sound)
	else:
		play_slot(win_sound)
		play_slot(coin_sound)


func give_item(prize: SlotPrize) -> String:
	if DialFox.variables.get(prize.item_variable, false):
		Wallet.add_scrap(config.duplicate_refund)
		return "DUPLICATE!  +%d SCRAP INSTEAD" % config.duplicate_refund
	DialFox.variables[prize.item_variable] = true
	DialFox.variable_changed.emit(String(prize.item_variable), true)
	get_tree().call_group("hideout_hud", "show_message", "GOT  %s" % prize.item_name.to_upper())
	return prize.banner_text


func current_cost() -> int:
	return Wallet.discounted(config.spin_cost)


func show_banner(text: String, color: Color) -> void:
	banner_label.text = text
	banner_label.modulate = color


func refresh_labels() -> void:
	scrap_label.text = "SCRAP  %d" % Wallet.scrap()
	free_label.text = "FREE SPINS  %d" % Wallet.free_spins()
	if Wallet.free_spins() > 0:
		cost_label.text = "THIS SPIN  FREE"
	else:
		cost_label.text = "COST  %d SCRAP" % current_cost()
	spin_button.text = "SPIN"


func on_variable_changed(_variable_name: String, _value: Variant) -> void:
	if is_open:
		refresh_labels()


func play_slot(slot: AudioStreamPlayer) -> void:
	if slot.stream:
		slot.play()
