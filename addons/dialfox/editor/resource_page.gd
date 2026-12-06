@tool
extends HSplitContainer

const Style := preload("ds_style.gd")

signal log_message(text: String, severity: String)
signal resource_edited(res: Resource)
signal resources_refreshed

var paths: Array[String] = []
var resource: Resource
var path: String = ""

var _list: ItemList
var _filter: LineEdit
var _count_label: Label
var _title: Label
var _save_btn: Button
var _banner: PanelContainer
var _banner_label: Label
var _issues_panel: PanelContainer
var _issues_box: VBoxContainer
var _empty: Control
var _editor_box: VBoxContainer
var _side: VBoxContainer
var _dirty: bool = false
var _dialog: EditorFileDialog
var _delete_dialog: ConfirmationDialog
var _refresh_timer: Timer
var _holder: Control


func _script_class() -> String: return ""


func _singular() -> String: return "resource"


func _default_folder() -> String: return "res://"


func _new_resource(_target_path: String) -> Resource: return null


func _open_resource(_res: Resource) -> void: pass


func _accepts(res: Resource) -> bool: return res != null


func _clear_editor() -> void: pass


func _item_text(res: Resource, p: String) -> String: return p.get_file().get_basename()


func _item_icon(_res: Resource) -> Texture2D: return null


func _build_side(_side_box: VBoxContainer) -> void: pass


func _build_list_extras(_bar: HBoxContainer) -> void: pass


func _is_builtin(p: String) -> bool: return p.begins_with(DialogueSettings.addon_dir())


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250
	add_child(left)
	var top := HBoxContainer.new()
	left.add_child(top)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Search..."
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_t: String): _fill())
	top.add_child(_filter)
	var new_btn := Style.button("New", "Add", "Create a new %s" % _singular())
	new_btn.pressed.connect(_request_new)
	top.add_child(new_btn)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(32, 32)
	_list.icon_mode = ItemList.ICON_MODE_LEFT
	_list.allow_reselect = true
	_list.item_selected.connect(_on_list_selected)
	left.add_child(_list)
	var bottom := HBoxContainer.new()
	left.add_child(bottom)
	var dup := Style.button("Duplicate", "Duplicate")
	dup.pressed.connect(_duplicate)
	bottom.add_child(dup)
	var del := Style.button("Delete", "Remove")
	del.pressed.connect(_request_delete)
	bottom.add_child(del)
	bottom.add_child(Style.spacer())
	_count_label = Style.label("", 0, Style.dim_text())
	bottom.add_child(_count_label)
	_build_list_extras(bottom)

	var inner := HSplitContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(inner)

	_holder = VBoxContainer.new()
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holder.custom_minimum_size.x = 380
	inner.add_child(_holder)

	var head := HBoxContainer.new()
	_holder.add_child(head)
	_title = Style.heading("")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_title)
	var validate := Style.button("Check", "StatusSuccess", "Look for missing files and invalid settings")
	validate.pressed.connect(_validate)
	head.add_child(validate)
	_save_btn = Style.button("Save", "Save")
	_save_btn.pressed.connect(save)
	head.add_child(_save_btn)

	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", Style.box(Style.warning() * Color(1, 1, 1, 0.12), 3, Style.warning() * Color(1, 1, 1, 0.5), 1, 6))
	_banner_label = Style.note("")
	_banner.add_child(_banner_label)
	_banner.hide()
	_holder.add_child(_banner)

	_issues_panel = Style.panel(6)
	_issues_box = VBoxContainer.new()
	_issues_panel.add_child(_issues_box)
	_issues_panel.hide()
	_holder.add_child(_issues_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_holder.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 6)
	scroll.add_child(pad)
	_editor_box = VBoxContainer.new()
	_editor_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_box.add_theme_constant_override("separation", 8)
	pad.add_child(_editor_box)

	var empty_center := CenterContainer.new()
	empty_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_center.add_child(Style.empty_state("thinking", "Nothing selected",
		"Pick one from the list on the left, or press New.", 72))
	_empty = empty_center
	_holder.add_child(_empty)

	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 340
	inner.add_child(_side)
	_build_side(_side)

	_dialog = EditorFileDialog.new()
	_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	_dialog.add_filter("*.tres", "Resource")
	_dialog.file_selected.connect(_on_path_chosen)
	add_child(_dialog)
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.confirmed.connect(_do_delete)
	add_child(_delete_dialog)

	_refresh_timer = Timer.new()
	_refresh_timer.one_shot = true
	_refresh_timer.wait_time = 0.4
	_refresh_timer.timeout.connect(refresh)
	add_child(_refresh_timer)
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_refresh_timer.start)

	_show_editor(false)
	refresh()


func _exit_tree() -> void:
	var efs := EditorInterface.get_resource_filesystem()
	if efs != null and _refresh_timer != null and efs.filesystem_changed.is_connected(_refresh_timer.start):
		efs.filesystem_changed.disconnect(_refresh_timer.start)


func _show_editor(on: bool) -> void:
	_editor_box.get_parent().get_parent().visible = on
	_empty.visible = not on
	_save_btn.visible = on
	if not on:
		_banner.hide()
		_title.text = ""


func refresh() -> void:
	paths.clear()
	var root := EditorInterface.get_resource_filesystem().get_filesystem()
	if root != null:
		_scan(root)
	paths.sort()
	_fill()
	resources_refreshed.emit()


func _scan(dir: EditorFileSystemDirectory) -> void:
	for i in dir.get_file_count():
		var file_path := dir.get_file_path(i)
		if dir.get_file_script_class_name(i) == _script_class() and file_path.get_extension().to_lower() in ["tres", "res"]:
			paths.append(file_path)
	for i in dir.get_subdir_count():
		_scan(dir.get_subdir(i))


func _fill() -> void:
	var keep := path
	var needle := _filter.text.strip_edges().to_lower()
	_list.clear()
	var shown := 0
	for p in paths:
		var res: Resource = load(p) as Resource
		if not _accepts(res):
			continue
		var text := _item_text(res, p)
		if needle != "" and not (text.to_lower().contains(needle) or p.to_lower().contains(needle)):
			continue
		var idx := _list.add_item(text + ("   (built-in)" if _is_builtin(p) else ""), _item_icon(res))
		_list.set_item_metadata(idx, p)
		_list.set_item_tooltip(idx, p)
		if p == keep:
			_list.select(idx)
		shown += 1
	_count_label.text = "%d" % paths.size()


func select_path(p: String) -> void:
	for i in _list.item_count:
		if String(_list.get_item_metadata(i)) == p:
			_list.select(i)
			_on_list_selected(i)
			return


func _on_list_selected(i: int) -> void:
	var p := String(_list.get_item_metadata(i))
	if _dirty:
		save()
	var res: Resource = load(p) as Resource
	if not _accepts(res):
		log_message.emit("%s is not a valid %s (the file failed to load or has a different type)." % [p, _singular()], "error")
		return
	resource = res
	path = p
	_dirty = false
	_issues_panel.hide()
	_show_editor(true)
	_banner.visible = _is_builtin(p)
	_banner_label.text = "This is a built-in %s. Edits change the addon's own file. Press Duplicate to make your own copy first." % _singular()
	_update_title()
	_open_resource(res)


func _update_title() -> void:
	_title.text = "%s%s" % [path.get_file(), "  •" if _dirty else ""]
	_save_btn.disabled = not _dirty


func mark_dirty() -> void:
	_dirty = true
	_update_title()
	resource_edited.emit(resource)


func is_dirty() -> bool:
	return _dirty


func save() -> void:
	if resource == null or path == "":
		return
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		log_message.emit("Could not save %s (error %d)." % [path, err], "error")
		return
	EditorInterface.get_resource_filesystem().update_file(path)
	_dirty = false
	_update_title()
	log_message.emit("Saved %s" % path, "info")


func save_if_dirty() -> void:
	if _dirty:
		save()


func _request_new() -> void:
	var folder := _default_folder()
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
	_dialog.title = "New %s" % _singular()
	_dialog.current_path = folder.path_join("new_%s.tres" % _singular())
	_dialog.popup_centered_ratio(0.6)


func _on_path_chosen(target: String) -> void:
	if target.get_extension() == "":
		target += ".tres"
	var res := _new_resource(target)
	if res == null:
		return
	_write_new(res, target)


func _write_new(res: Resource, target: String) -> void:
	var err := ResourceSaver.save(res, target)
	if err != OK:
		log_message.emit("Could not create %s (error %d)." % [target, err], "error")
		return
	log_message.emit("Created %s" % target, "info")
	EditorInterface.get_resource_filesystem().update_file(target)
	if not paths.has(target):
		paths.append(target)
		paths.sort()
	_fill()
	select_path(target)
	EditorInterface.get_resource_filesystem().scan()


func _duplicate() -> void:
	if resource == null:
		return
	save_if_dirty()
	var copy := resource.duplicate(true)
	_prepare_copy(copy)
	var target := path.get_base_dir()
	if _is_builtin(path):
		target = _default_folder()
		if not DirAccess.dir_exists_absolute(target):
			DirAccess.make_dir_recursive_absolute(target)
	var base := path.get_file().get_basename() + "_copy"
	var candidate := target.path_join(base + ".tres")
	var n := 2
	while FileAccess.file_exists(candidate):
		candidate = target.path_join("%s%d.tres" % [base, n])
		n += 1
	_write_new(copy, candidate)


func _prepare_copy(_copy: Resource) -> void:
	pass


func _request_delete() -> void:
	if resource == null:
		return
	_delete_dialog.title = "Delete %s" % _singular()
	_delete_dialog.dialog_text = "Move %s to the trash?\nDialogues that use it will fall back to automatic defaults." % path
	_delete_dialog.popup_centered()


func _do_delete() -> void:
	if path == "":
		return
	OS.move_to_trash(ProjectSettings.globalize_path(path))
	log_message.emit("Moved %s to the trash." % path, "info")
	resource = null
	path = ""
	_dirty = false
	_clear_editor()
	_show_editor(false)
	EditorInterface.get_resource_filesystem().scan()
	var still: Array[String] = []
	for p in paths:
		if FileAccess.file_exists(p):
			still.append(p)
	paths = still
	_fill()


func _validate() -> void:
	var out: Array = []
	if resource != null:
		for dep in ResourceLoader.get_dependencies(path):
			var res_part := ""
			for piece in String(dep).split("::"):
				if piece.begins_with("res://"):
					res_part = piece
			if res_part != "" and not ResourceLoader.exists(res_part):
				out.append({"severity": "error", "message": "%s: missing file %s" % [path.get_file(), res_part]})
		_check(out)
	_show_issues(out)
	for o in out:
		log_message.emit(String(o["message"]), String(o["severity"]))


func _show_issues(out: Array) -> void:
	for c in _issues_box.get_children():
		_issues_box.remove_child(c)
		c.queue_free()
	if out.is_empty():
		var ok := HBoxContainer.new()
		var happy: TextureRect = Style.mascot("happy", 48)
		if happy != null:
			ok.add_child(happy)
		ok.add_child(Style.label("Looks good: no problems found."))
		_issues_box.add_child(ok)
	for o in out:
		var row := HBoxContainer.new()
		var ic := TextureRect.new()
		var icon_name := "StatusError" if o["severity"] == "error" else ("StatusWarning" if o["severity"] == "warning" else "NodeInfo")
		ic.texture = Style.icon(icon_name)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var l := Style.note(String(o["message"]))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_issues_box.add_child(row)
	var close := Style.button("Dismiss", "Close")
	close.flat = true
	close.pressed.connect(func(): _issues_panel.hide())
	_issues_box.add_child(close)
	_issues_panel.show()


func _check(_out: Array) -> void:
	pass
