extends TvPage

const CARD_SCENE := preload("res://Scenes/menu/parts/world_card.tscn")
const CARD_SPACING := 360.0
const FAR_SPACING := 220.0
const SIDE_SCALE := 0.7
const SLIDE_TIME := 0.4

@onready var card_track: Control = %CardTrack
@onready var info_label: Label = %InfoLabel
@onready var progress_label: Label = %ProgressLabel
@onready var left_button: Button = %LeftButton
@onready var right_button: Button = %RightButton

var worlds: Array[WorldData] = []
var cards: Array[WorldCard] = []
var selected_index := 0
var slide_tween: Tween
var carousel_position := 0.0:
	set(value):
		carousel_position = value
		layout_cards()


func _ready() -> void:
	left_button.pressed.connect(move_selection.bind(-1))
	right_button.pressed.connect(move_selection.bind(1))


func refresh() -> void:
	for card in cards:
		card.free()
	cards.clear()
	worlds = Game.LEVELS.visible_worlds()
	for index in worlds.size():
		var card := CARD_SCENE.instantiate() as WorldCard
		card_track.add_child(card)
		card.setup(worlds[index], index + 1)
		card.pressed.connect(on_card_pressed.bind(index))
		cards.append(card)
	selected_index = clampi(SaveData.last_world, 0, worlds.size() - 1)
	carousel_position = float(selected_index)
	update_selection()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		move_selection(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		move_selection(1)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		enter_selected_world()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			move_selection(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move_selection(1)


func move_selection(step: int) -> void:
	var target := selected_index + step
	if target < 0 or target >= cards.size():
		UiSounds.play_error()
		return
	select_index(target)


func select_index(index: int) -> void:
	selected_index = index
	UiSounds.play_focus()
	if slide_tween:
		slide_tween.kill()
	slide_tween = create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	slide_tween.tween_property(self, "carousel_position", float(index), SLIDE_TIME)
	update_selection()


func on_card_pressed(index: int) -> void:
	if index == selected_index:
		enter_selected_world()
	else:
		select_index(index)
		cards[index].set_selected(true)


func enter_selected_world() -> void:
	var world := worlds[selected_index]
	if not world.is_playable():
		UiSounds.play_error()
		cards[selected_index].shake()
		return
	UiSounds.play_confirm()
	Game.selected_world = world
	SaveData.set_last_world(selected_index)
	page_requested.emit(&"levels")


func update_selection() -> void:
	for index in cards.size():
		cards[index].set_selected(index == selected_index)
	var world := worlds[selected_index]
	info_label.text = world.description
	progress_label.text = "WORLD %d / %d" % [selected_index + 1, worlds.size()]
	left_button.modulate.a = 0.3 if selected_index == 0 else 1.0
	right_button.modulate.a = 0.3 if selected_index == cards.size() - 1 else 1.0


func layout_cards() -> void:
	var center := card_track.size / 2.0
	for index in cards.size():
		var card := cards[index]
		var offset := index - carousel_position
		var distance := absf(offset)
		var travel := minf(distance, 1.0) * CARD_SPACING + maxf(distance - 1.0, 0.0) * FAR_SPACING
		var shade := lerpf(1.0, 0.55, clampf(distance, 0.0, 1.0))
		var fade := 1.0 - clampf(distance - 1.0, 0.0, 1.0)
		card.visible = fade > 0.01
		card.scale = Vector2.ONE * lerpf(1.0, SIDE_SCALE, clampf(distance, 0.0, 1.0))
		card.position = center + Vector2(signf(offset) * travel, 0.0) - card.size / 2.0
		card.modulate = Color(shade, shade, shade, fade)
		card.z_index = 10 - roundi(distance * 3.0)
