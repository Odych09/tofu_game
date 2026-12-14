class_name RavioliBattle
extends Node2D
## McDaniel vs. Ravioli. This script only decides what happens next; the nodes do the actual work.

signal encounter_finished(outcome: StringName)

const DIALOGUE_DIR := "res://resources/dialogues/ravioli/"
const TRUST_NEEDED_TO_SPARE := 3
const SOY_SAUCE_HEAL := 10
const SANDWICH_HEAL := 8
const MAX_FIGHT_DAMAGE := 30
const MIN_FIGHT_DAMAGE := 8

## Scene to go to when the fight is over. Leave empty to just emit encounter_finished.
@export_file("*.tscn") var next_scene_path := ""

var outcome: StringName = &""
var aborted := false

var _turn := 0
var _finale_is_friendly := false
var _section_pick_counts := {}
var _locked_attack: StringName = &""
var _hits_this_attack := 0
var _soy_sauces := 2
var _sandwiches := 1
var _confirm_actions: Array[String] = ["battle_confirm"]
var _skip_action_before := ""
var _accept_actions_before: Array[String] = []

@onready var stage: Node2D = $Stage
@onready var ravioli: Ravioli = $Stage/Ravioli
@onready var box: BattleBox = $Stage/BattleBox
@onready var soul: Soul = $Stage/Soul
@onready var bullets: Node2D = $Stage/Bullets
@onready var attack_bar: AttackBar = $Stage/AttackBar
@onready var damage_popup: Label = $Stage/DamagePopup
@onready var menu: BattleMenu = $UI/BattleMenu
@onready var music: MusicClock = $Audio/Music
@onready var sfx: BattleSfx = $Audio/Sfx
@onready var attacks: Node = $Attacks
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var game_over_screen: Control = $Overlay/GameOver
@onready var end_card: Control = $Overlay/EndCard
@onready var end_card_outcome: Label = $Overlay/EndCard/Outcome


func _ready() -> void:
	_prepare_dialogue()
	_prepare_menu()
	soul.hp_changed.connect(menu.set_hp)
	soul.damaged.connect(_on_soul_damaged)
	soul.healed.connect(func(_amount: int) -> void: sfx.play(&"heal"))
	soul.died.connect(_on_soul_died)
	menu.sound_requested.connect(sfx.play)
	menu.commands_shown.connect(_show_flavor_text)
	menu.commands_left.connect(_hide_flavor_text)
	menu.set_hp(soul.hp, soul.max_hp)
	for attack in attacks.get_children():
		attack.battle = self
	await run_encounter()


func _exit_tree() -> void:
	DialFox.unregister_command("face")
	DialFox.unregister_command("anim")
	DialFox.unregister_command("sfx")
	DialFox.unregister_command("shake")
	DialFox.unregister_command("theme")
	if _skip_action_before != "":
		DialFox.accept_actions = _accept_actions_before
		DialFox.skip_action = _skip_action_before
		DialFox.set_style(null)


# --- the whole fight, top to bottom ------------------------------------------------

func run_encounter() -> void:
	await play_intro()
	while outcome == &"" and not _finale_is_due() and not _finale_is_friendly:
		await player_turn()
		if outcome != &"" or _finale_is_friendly or _finale_is_due():
			break
		await enemy_turn()
	if outcome == &"":
		await run_finale()
	if outcome == &"":
		await play_dialogue("endings", "final_choice")
		outcome = StringName(DialFox.variables.get("rv_outcome", "ravioli_dead"))
	await finish()


func play_intro() -> void:
	music.start_track()
	ravioli.animation_player.play(&"idle")
	animation_player.play(&"intro")
	await animation_player.animation_finished
	await play_dialogue("intro", "encounter")


func player_turn() -> void:
	_turn += 1
	_locked_attack = _pick_attack(music.time + 10.0)
	DialFox.variables["rv_flavor"] = String(_locked_attack)
	_prepare_menu()
	box.reset_size(0.25)
	var command := await menu.choose()
	match command["kind"]:
		&"fight":
			await do_fight()
		&"act":
			await play_dialogue("acts", String(command["id"]))
		&"item":
			await do_item(command["id"])
		&"mercy":
			await do_mercy(command["id"])
		&"interrupt":
			await play_dialogue("finale", "menu_taken")
	_update_spareable()


func enemy_turn() -> void:
	var attack := attacks.get_node(NodePath(String(_locked_attack))) as RavioliAttack
	await play_dialogue("attacks", String(_locked_attack))
	if outcome != &"":
		return
	await run_attack(attack)
	DialFox.variables["rv_last_hits"] = _hits_this_attack
	if outcome == &"" and _hits_this_attack == 0:
		await play_dialogue("attacks", "dodged_all")


func run_attack(attack: RavioliAttack, fixed_start := -1.0) -> void:
	var start := fixed_start if fixed_start >= 0.0 else BattleTimeline.next_bar_after(music.time, 1.0)
	attack.start_time = start
	_hits_this_attack = 0
	await music.wait_until(start - 0.7)
	box.resize_to(attack.box_size, 0.4)
	await music.wait_until(start - 0.25)
	soul.set_bounds(box.get_inner_rect())
	soul.set_mode(attack.soul_mode)
	var inner := box.get_inner_rect()
	var spawn_y := inner.end.y - Soul.HALF_SIZE if attack.soul_mode == Soul.Mode.GRAVITY else inner.get_center().y
	soul.appear_at(Vector2(inner.get_center().x, spawn_y))
	sfx.play(&"encounter")
	await attack.run()
	_clear_bullets()
	soul.vanish()
	box.reset_size(0.3)


func run_finale() -> void:
	menu.hide_all()
	if music.time < BattleTimeline.FINALE_BUILDUP - 2.0 or music.time > BattleTimeline.FINALE_START - 3.0:
		# Too early (an early spare) or too late (a slow player): skip the song to just before the drop.
		music.jump_to(BattleTimeline.FINALE_BUILDUP)
	_cut_dialogue_at(BattleTimeline.FINALE_START - 0.6)
	await play_dialogue("finale", "buildup_friendly" if _finale_is_friendly else "buildup")
	if outcome != &"":
		return
	await music.wait_until(BattleTimeline.FINALE_START - 1.0)
	animation_player.play(&"finale_warning")
	var rat_race := attacks.get_node("RatRace") as RavioliAttack
	await run_attack(rat_race, BattleTimeline.FINALE_START)
	if outcome != &"":
		return
	await music.wait_until(BattleTimeline.FINALE_END)
	ravioli.play_reaction(&"tired")
	await play_dialogue("finale", "outro")


func finish() -> void:
	_clear_bullets()
	soul.vanish()
	menu.hide_all()
	if outcome == &"game_over":
		await show_game_over()
	else:
		animation_player.play(&"outro_fade")
		await animation_player.animation_finished
	encounter_finished.emit(outcome)
	await leave_encounter()


func leave_encounter() -> void:
	if next_scene_path != "":
		ScreenWipe.go_to(get_tree(), next_scene_path)
		return
	if get_tree().current_scene != self:
		return
	end_card_outcome.text = "Outcome: %s" % String(outcome).replace("_", " ")
	end_card.show()
	await _wait_for_confirm()
	get_tree().reload_current_scene()


# --- player commands ----------------------------------------------------------------

func do_fight() -> void:
	var accuracy := await attack_bar.run()
	if accuracy <= 0.0:
		sfx.play(&"miss")
		ravioli.play_reaction(&"dodge")
		show_popup("MISS", Color(0.7, 0.7, 0.7))
		await play_dialogue("fight", "miss")
		return
	var damage := roundi(lerpf(MIN_FIGHT_DAMAGE, MAX_FIGHT_DAMAGE, accuracy))
	animation_player.play(&"slash")
	sfx.play(&"slash")
	await animation_player.animation_finished
	sfx.play(&"hit_enemy")
	ravioli.take_damage(damage)
	ravioli.play_reaction(&"hurt")
	ravioli.set_expression(&"hurt")
	show_popup(str(damage), Color(1, 0.3, 0.3))
	DialFox.variables["rv_hits"] = int(DialFox.variables["rv_hits"]) + 1
	await get_tree().create_timer(0.6).timeout
	if ravioli.hp <= 0:
		outcome = &"defeated"
		music.wind_down(2.5)
		await play_dialogue("fight", "knocked_out")
		await play_dialogue("endings", "poisoned_by_bite")
		outcome = StringName(DialFox.variables.get("rv_outcome", "ravioli_dead"))
		return
	await play_dialogue("fight", "hit")


func do_item(item_id: StringName) -> void:
	if item_id == &"soy_sauce":
		_soy_sauces -= 1
		soul.heal(SOY_SAUCE_HEAL)
		await play_dialogue("items", "soy_sauce")
	else:
		_sandwiches -= 1
		DialFox.variables["rv_ate_sandwich"] = 1
		soul.heal(SANDWICH_HEAL)
		await play_dialogue("items", "sandwich")


func do_mercy(mercy_id: StringName) -> void:
	if mercy_id == &"flee":
		await play_dialogue("mercy", "flee")
	elif int(DialFox.variables["rv_trust"]) >= TRUST_NEEDED_TO_SPARE:
		_finale_is_friendly = true
		await play_dialogue("mercy", "spare_accepted")
	else:
		await play_dialogue("mercy", "spare_refused")


# --- helpers ------------------------------------------------------------------------

func play_dialogue(file_name: String, label := "") -> void:
	DialFox.accept_actions = _confirm_actions
	if DialFox.is_active:
		DialFox.end_dialogue()
	if DialFox.start(DIALOGUE_DIR + file_name + ".dlg", label):
		await DialFox.dialogue_finished
	ravioli.set_expression(&"neutral")


func slam_effect() -> void:
	sfx.play(&"thud")
	animation_player.play(&"finale_slam")


func show_popup(text: String, color: Color) -> void:
	damage_popup.text = text
	damage_popup.modulate = color
	damage_popup.global_position = ravioli.global_position + Vector2(-60, -140)
	damage_popup.show()
	var tween := create_tween()
	tween.tween_property(damage_popup, "global_position:y", damage_popup.global_position.y - 50.0, 0.5)
	tween.tween_interval(0.5)
	tween.tween_callback(damage_popup.hide)


func show_game_over() -> void:
	music.stop()
	game_over_screen.show()
	animation_player.play(&"game_over")
	await animation_player.animation_finished
	await _wait_for_confirm()


func _prepare_dialogue() -> void:
	_accept_actions_before.assign(DialFox.accept_actions)
	_skip_action_before = DialFox.skip_action
	DialFox.skip_action = "battle_cancel"
	DialFox.register_target("ravioli", ravioli)
	DialFox.register_target("tofu", soul)
	DialFox.register_command("face", func(args: Array) -> void: ravioli.set_expression(StringName(args[0])))
	DialFox.register_command("anim", func(args: Array) -> void: ravioli.play_reaction(StringName(args[0])))
	DialFox.register_command("sfx", func(args: Array) -> void: sfx.play(StringName(args[0])))
	DialFox.register_command("theme", _switch_dialogue_theme)
	DialFox.register_command("shake", func(args: Array) -> void: animation_player.play(&"shake_%s" % args[0]))
	DialFox.line_started.connect(_on_dialogue_line_started)
	for variable_name in ["rv_trust", "rv_hits", "rv_squeaks", "rv_flips", "rv_business", "rv_coin_seen",
			"rv_coin_admired", "rv_checked", "rv_ate_sandwich", "rv_last_hits", "rv_turn", "rv_was_spared"]:
		DialFox.variables[variable_name] = 0
	DialFox.variables["rv_outcome"] = "ravioli_dead"
	DialFox.variables["rv_flavor"] = "MeatballSpecial"


# DialFox rebuilds its box when the theme changes. Doing that while the box is still handling the
# key press that advanced the line makes it free itself mid-input, so wait a frame first.
func _switch_dialogue_theme(args: Array) -> void:
	await get_tree().process_frame
	DialFox.set_style_by_name(String(args[0]))


func _prepare_menu() -> void:
	menu.acts = [{"id": &"check", "label": "Check"}, {"id": &"squeak", "label": "Squeak"},
			{"id": &"business", "label": "Ask About Business"}, {"id": &"flip", "label": "Do A Flip"}]
	if int(DialFox.variables["rv_coin_seen"]) > 0:
		menu.acts.append({"id": &"coin", "label": "Admire The Coin"})
	menu.items = []
	if _soy_sauces > 0:
		menu.items.append({"id": &"soy_sauce", "label": "Soy Sauce x%d" % _soy_sauces})
	if _sandwiches > 0:
		menu.items.append({"id": &"sandwich", "label": "Half Sandwich"})
	menu.mercy_options = [{"id": &"spare", "label": "Spare"}, {"id": &"flee", "label": "Flee"}]
	menu.enemy_hp_ratio = ravioli.get_hp_ratio()
	_update_spareable()


func _update_spareable() -> void:
	menu.enemy_spareable = int(DialFox.variables["rv_trust"]) >= TRUST_NEEDED_TO_SPARE


func _show_flavor_text() -> void:
	DialFox.accept_actions = []
	if DialFox.is_active:
		DialFox.end_dialogue()
	var label := "turn_one" if _turn == 1 else String(_locked_attack)
	DialFox.start(DIALOGUE_DIR + "flavor.dlg", label)


func _hide_flavor_text() -> void:
	if DialFox.is_active:
		DialFox.end_dialogue()


func _on_dialogue_line_started(line: Dictionary) -> void:
	if String(line.get("speaker", "")).to_lower() != "ravioli":
		return
	ravioli.set_expression(StringName(line.get("mood", "neutral")))
	ravioli.talk_for(String(line.get("text", "")).length() / 38.0)


func _on_soul_damaged(_amount: int) -> void:
	_hits_this_attack += 1
	sfx.play(&"hurt")
	animation_player.play(&"shake_small")


func _on_soul_died() -> void:
	outcome = &"game_over"
	aborted = true
	music.running = false
	sfx.play(&"soul_break")


func _pick_attack(predicted_time: float) -> StringName:
	var section := BattleTimeline.section_at(predicted_time)
	if not BattleTimeline.ATTACKS_PER_SECTION.has(section):
		section = &"breakdown"
	var pool: Array = BattleTimeline.ATTACKS_PER_SECTION[section]
	var picked_before: int = _section_pick_counts.get(section, 0)
	_section_pick_counts[section] = picked_before + 1
	return pool[picked_before % pool.size()]


func _process(_delta: float) -> void:
	if music.time >= BattleTimeline.MENU_FORCE_FINALE_AT and not _finale_is_friendly:
		menu.interrupt()


func _finale_is_due() -> bool:
	return music.time >= BattleTimeline.FINALE_BUILDUP


func _cut_dialogue_at(time: float) -> void:
	await music.wait_until(time)
	if DialFox.is_active and not aborted:
		DialFox.end_dialogue()


func _clear_bullets() -> void:
	get_tree().call_group(&"bullets", &"queue_free")


func _wait_for_confirm() -> void:
	await get_tree().create_timer(0.3).timeout
	while not Input.is_action_just_pressed(&"battle_confirm"):
		await get_tree().process_frame
