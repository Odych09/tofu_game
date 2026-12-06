@tool
extends VSplitContainer

const Style := preload("ds_style.gd")

signal file_activated(path: String)
signal outline_activated(line: int)
signal new_requested

var file_paths: Array[String] = []

var _tree: Tree
var _outline: Tree
var _filter: LineEdit
var _count: Label
var _refresh_timer: Timer
var _current_path: String = ""


func _ready() -> void:
	custom_minimum_size.x = 250
	var top := VBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(top)
	var bar := HBoxContainer.new()
	top.add_child(bar)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Search dialogues..."
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_t: String): _fill())
	bar.add_child(_filter)
	var new_btn := Style.button("", "Add", "New dialogue (Ctrl+N)")
	new_btn.pressed.connect(func(): new_requested.emit())
	bar.add_child(new_btn)
	var rescan := Style.button("", "Reload", "Rescan the project")
	rescan.pressed.connect(refresh)
	bar.add_child(rescan)

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_mouse_selected.connect(_on_file_clicked)
	_tree.item_activated.connect(_on_file_enter)
	top.add_child(_tree)
	_count = Style.label("", 0, Style.dim_text())
	top.add_child(_count)

	var bottom := VBoxContainer.new()
	bottom.custom_minimum_size.y = 120
	add_child(bottom)
	bottom.add_child(Style.heading("Outline"))
	_outline = Tree.new()
	_outline.hide_root = true
	_outline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outline.item_mouse_selected.connect(func(_pos: Vector2, _btn: int):
		var it := _outline.get_selected()
		if it != null:
			outline_activated.emit(int(it.get_metadata(0))))
	bottom.add_child(_outline)

	_refresh_timer = Timer.new()
	_refresh_timer.one_shot = true
	_refresh_timer.wait_time = 0.5
	_refresh_timer.timeout.connect(refresh)
	add_child(_refresh_timer)
	_connect_filesystem()
	refresh()


func _enter_tree() -> void:
	if is_node_ready():
		_connect_filesystem()
		_fill()


func _exit_tree() -> void:
	var efs := EditorInterface.get_resource_filesystem()
	if efs != null and _refresh_timer != null and efs.filesystem_changed.is_connected(_on_filesystem_changed):
		efs.filesystem_changed.disconnect(_on_filesystem_changed)


func _connect_filesystem() -> void:
	var efs := EditorInterface.get_resource_filesystem()
	if efs != null and not efs.filesystem_changed.is_connected(_on_filesystem_changed):
		efs.filesystem_changed.connect(_on_filesystem_changed)


func _on_filesystem_changed() -> void:
	if _refresh_timer != null and is_instance_valid(_refresh_timer):
		_refresh_timer.start()


func refresh() -> void:
	file_paths.clear()
	_scan_dlg("res://")
	var root := EditorInterface.get_resource_filesystem().get_filesystem()
	if root != null:
		_scan_efs(root)
	file_paths.sort()
	_fill()


func _scan_dlg(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() == "dlg":
			file_paths.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_scan_dlg(dir.path_join(d))


func _scan_efs(dir: EditorFileSystemDirectory) -> void:
	for i in dir.get_file_count():
		var file_path := dir.get_file_path(i)
		if dir.get_file_script_class_name(i) == "DialogueScript" and file_path.get_extension().to_lower() in ["tres", "res"]:
			file_paths.append(file_path)
	for i in dir.get_subdir_count():
		_scan_efs(dir.get_subdir(i))


var _fill_pending: bool = false


func _fill() -> void:
	if _fill_pending:
		return

	_fill_pending = true
	call_deferred("_fill_deferred")


func _fill_deferred() -> void:
	_fill_pending = false

	if not is_inside_tree():
		return

	if not is_instance_valid(_tree) or not is_instance_valid(_filter):
		return

	_tree.clear()

	var root := _tree.create_item()
	if root == null:
		return
	var current_leaf: TreeItem = null
	var needle := _filter.text.strip_edges().to_lower()
	var folders := {}
	var shown := 0

	var folder_icon := Style.icon("Folder")
	var dlg_icon := Style.icon("TextFile")
	var res_icon := Style.icon("Script")

	for p in file_paths:
		var rel := p.trim_prefix("res://")

		if needle != "" and not rel.to_lower().contains(needle):
			continue

		var parent := root
		var acc := ""
		var parts := rel.split("/")

		for i in parts.size() - 1:
			acc = acc.path_join(parts[i])

			if not folders.has(acc):
				var fi := _tree.create_item(parent)
				fi.set_text(0, parts[i])
				fi.set_icon(0, folder_icon)
				fi.set_selectable(0, false)
				folders[acc] = fi

			parent = folders[acc]

		var leaf := _tree.create_item(parent)
		leaf.set_text(0, parts[parts.size() - 1])
		leaf.set_icon(0, dlg_icon if p.ends_with(".dlg") else res_icon)
		leaf.set_metadata(0, p)
		leaf.set_tooltip_text(0, p)

		if p == _current_path:
			leaf.set_custom_bg_color(
				0, Style.accent() * Color(1, 1, 1, 0.18)
			)

		shown += 1

	if current_leaf != null:
		current_leaf.select(0)

	if is_instance_valid(_count):
		_count.text = "%d dialogue%s" % [
			file_paths.size(),
			"" if file_paths.size() == 1 else "s"
		]


func _on_file_clicked(_pos: Vector2, button: int) -> void:
	var it := _tree.get_selected()
	if button == MOUSE_BUTTON_LEFT and it != null and it.get_metadata(0) != null:
		file_activated.emit(String(it.get_metadata(0)))


func _on_file_enter() -> void:
	var it := _tree.get_selected()
	if it != null and it.get_metadata(0) != null:
		file_activated.emit(String(it.get_metadata(0)))


func set_current(path: String) -> void:
	_current_path = path
	_fill()


var _outline_nodes: Array = []
var _outline_pending: bool = false


func set_outline(nodes: Array) -> void:
	_outline_nodes = nodes.duplicate(true)
	if _outline_pending:
		return
	_outline_pending = true
	call_deferred("_set_outline_deferred")


func _set_outline_deferred() -> void:
	_outline_pending = false
	if not is_inside_tree():
		return

	if not is_instance_valid(_outline):
		return

	var nodes: Array = _outline_nodes
	_outline.clear()

	var root := _outline.create_item()
	if root == null:
		return
	var label_icon := Style.icon("Bookmark")
	var q_icon := Style.icon("Help")
	var last_label: TreeItem = root

	for item in nodes:
		var n: Dictionary = item

		match String(n.get("type", "")):
			"label":
				last_label = _outline.create_item(root)
				last_label.set_text(0, "~ " + String(n["name"]))
				last_label.set_icon(0, label_icon)
				last_label.set_metadata(
					0, int(n.get("src_line", 0))
				)

			"choice":
				var c := _outline.create_item(last_label)
				c.set_text(
					0, "? " + String(n.get("text", "")).left(40)
				)
				c.set_icon(0, q_icon)
				c.set_metadata(
					0, int(n.get("src_line", 0))
				)
