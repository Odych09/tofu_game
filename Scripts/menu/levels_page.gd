extends TvPage

const CARD_SCENE := preload("res://Scenes/menu/parts/level_card.tscn")
const SCROLL_TIME := 0.3
const CARD_FADE_DELAY := 0.07

@onready var scroll: ScrollContainer = %Scroll
@onready var card_row: HBoxContainer = %CardRow
@onready var subtitle_label: Label = %SubtitleLabel
@onready var heading_label: Label = %HeadingLabel

var first_card: LevelCard
var scroll_tween: Tween


func refresh() -> void:
	for child in card_row.get_children():
		child.free()
	first_card = null
	var world := Game.selected_world
	if world == null:
		world = Game.LEVELS.visible_worlds()[0]
	subtitle_label.text = world.subtitle
	heading_label.text = world.display_name
	var number := 1
	for level in world.visible_levels():
		var card := CARD_SCENE.instantiate() as LevelCard
		card_row.add_child(card)
		card.setup(level, number)
		card.chosen.connect(start_level)
		card.focus_entered.connect(scroll_to_card.bind(card))
		fade_in_card(card, number - 1)
		if first_card == null and level.is_playable():
			first_card = card
		number += 1
	scroll.scroll_horizontal = 0


func fade_in_card(card: LevelCard, order: int) -> void:
	card.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(order * CARD_FADE_DELAY)
	tween.tween_property(card, "modulate:a", 1.0, 0.25)


func focus_first() -> void:
	if first_card:
		first_card.grab_focus()


func scroll_to_card(card: LevelCard) -> void:
	var card_center := card.global_position.x - scroll.global_position.x + scroll.scroll_horizontal + card.size.x / 2.0
	var target := int(card_center - scroll.size.x / 2.0)
	if scroll_tween:
		scroll_tween.kill()
	scroll_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	scroll_tween.tween_property(scroll, "scroll_horizontal", target, SCROLL_TIME)


func start_level(level: LevelData) -> void:
	ScreenWipe.go_to(get_tree(), level.scene_path)
