class_name TvPage
extends Control

signal page_requested(page_id: StringName)
signal back_requested

@export var page_id: StringName
@export var back_page_id: StringName = &"hub"
@export var focus_on_open: Control


func open(_came_from: StringName = &"") -> void:
	visible = true
	refresh()
	focus_first.call_deferred()


func close() -> void:
	visible = false


func refresh() -> void:
	pass


func focus_first() -> void:
	if focus_on_open:
		focus_on_open.grab_focus()
	else:
		get_viewport().gui_release_focus()
