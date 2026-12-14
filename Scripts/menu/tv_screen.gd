class_name TvScreen
extends Control

signal exit_requested
signal page_changed

const FIRST_PAGE := &"attract"
const HOME_PAGE := &"hub"

@onready var pages_root: Control = $Pages

var pages := {}
var current_id := &""


func _ready() -> void:
	for child in pages_root.get_children():
		var page := child as TvPage
		if page == null:
			continue
		pages[page.page_id] = page
		page.visible = false
		page.page_requested.connect(show_page)
		page.back_requested.connect(go_back.bind(page))
	show_page(FIRST_PAGE, false)


func _unhandled_input(event: InputEvent) -> void:
	if current_id == FIRST_PAGE or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	UiSounds.play_back()
	go_back(pages[current_id])


func go_back(page: TvPage) -> void:
	if page.back_page_id == &"":
		exit_requested.emit()
	else:
		show_page(page.back_page_id)


func show_page(page_id: StringName, announce := true) -> void:
	if not pages.has(page_id):
		push_warning("TvScreen: no page called %s" % page_id)
		return
	var came_from := current_id
	current_id = page_id
	for page in pages.values():
		page.close()
	pages[page_id].open(came_from)
	if announce:
		page_changed.emit()
