@tool
extends VBoxContainer

const Types := preload("dialogue_graph_types.gd")
const Style := preload("../ds_style.gd")

signal changed
signal issues_changed(issues: Array)

const PORT_COLOR := Color(0.78, 0.8, 0.84)
const NODE_WIDTH := 270.0
const UNDO_LIMIT := 100

var model: DialogueGraphModel = DialogueGraphModel.new()

var _graph: GraphEdit
var _add_menu: PopupMenu
var _search: LineEdit
var _problems_btn: Button
var _undo_btn: Button
var _redo_btn: Button
var _empty: Control
var _typing_timer: Timer
var _validate_timer: Timer

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _typing_open: bool = false
var _clipboard: Dictionary = {}
var _paste_count: int = 0
var _layout_dirty: bool = false
var _pending: Dictionary = {}
var _menu_pos: Vector2 = Vector2.ZERO
var _speakers: Dictionary = {}
var _issues: Array = []
var _issue_labels: Dictionary = {}
var _search_hits: Array[int] = []
var _search_index: int = 0
var _building: bool = false
var _graph_mode_active: bool = true
var _rebuild_gen: int = 0
var _connections_dirty: bool = false
var _fit_pending: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		call_deferred("_sync_graph_attachment")
	elif what == NOTIFICATION_PREDELETE:
		if _graph != null and is_instance_valid(_graph) and _graph.get_parent() == null:
			_graph.free()


func set_graph_active(active: bool) -> void:
	_graph_mode_active = active
	_sync_graph_attachment()


func _sync_graph_attachment() -> void:
	if not is_node_ready() or _graph == null or not is_instance_valid(_graph):
		return
	var should_attach := _graph_mode_active and is_visible_in_tree()
	var attached := _graph.get_parent() == self
	if should_attach and not attached:
		add_child(_graph)
		move_child(_graph, 1)
		_graph.zoom = clampf(_graph.zoom, _graph.zoom_min, _graph.zoom_max)
		if _connections_dirty:
			_schedule_connection_sync()
		if _fit_pending:
			_fit_pending = false
			call_deferred("_fit_view")
	elif not should_attach and attached:
		remove_child(_graph)


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 2)
	add_child(_build_toolbar())

	_graph = GraphEdit.new()
	_graph.zoom_min = 0.25
	_graph.zoom_max = 2.0
	_graph.zoom = 1.0
	_graph.minimap_enabled = false
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph.snapping_enabled = true
	_graph.snapping_distance = 20
	_graph.show_grid = true
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.connection_lines_antialiased = true
	_graph.connection_request.connect(_on_connection_request)
	_graph.disconnection_request.connect(_on_disconnection_request)
	_graph.connection_to_empty.connect(_on_connection_to_empty)
	_graph.delete_nodes_request.connect(_on_delete_request)
	_graph.copy_nodes_request.connect(_on_copy)
	_graph.paste_nodes_request.connect(_on_paste)
	_graph.duplicate_nodes_request.connect(_on_duplicate)
	_graph.popup_request.connect(_on_popup_request)
	_graph.begin_node_move.connect(_push_undo)
	_graph.end_node_move.connect(_on_end_move)
	add_child(_graph)

	_empty = Style.empty_state("thinking", "Nothing here yet",
		"Right-click the canvas to add a node, or drag a wire out of Start and let go.", 72)
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graph.add_child(_empty)
	_empty.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_empty.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_empty.grow_vertical = Control.GROW_DIRECTION_BOTH
	_empty.visible = false

	_add_menu = PopupMenu.new()
	_populate_add_menu(_add_menu)
	_add_menu.id_pressed.connect(_on_add_menu)
	add_child(_add_menu)

	_typing_timer = Timer.new()
	_typing_timer.one_shot = true
	_typing_timer.wait_time = 0.9
	_typing_timer.timeout.connect(func(): _typing_open = false)
	add_child(_typing_timer)
	_validate_timer = Timer.new()
	_validate_timer.one_shot = true
	_validate_timer.wait_time = 0.35
	_validate_timer.timeout.connect(_revalidate)
	add_child(_validate_timer)
	_rebuild()


func load_text(text: String) -> void:
	model = DialogueGraphModel.from_text(text)
	model.auto_layout()
	_undo.clear()
	_redo.clear()
	_layout_dirty = false
	_clipboard = {}
	if _graph != null:
		_rebuild()
		call_deferred("_fit_view")


func is_dirty() -> bool:
	return model.modified or _layout_dirty


func is_modified() -> bool:
	return model.modified


func serialize() -> Dictionary:
	var text: String = model.to_text(true)
	var reason: String = model.verify(text)
	return {"ok": reason == "", "text": text, "error": reason}


func set_speakers(speakers: Dictionary) -> void:
	_speakers = speakers


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(model.snapshot())
	model.restore(_undo.pop_back())
	_after_history()


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(model.snapshot())
	model.restore(_redo.pop_back())
	_after_history()


func focus_node(id: int) -> void:
	var gn: GraphNode = _node_of(id)
	if gn == null:
		return
	for c in _graph.get_children():
		if c is GraphNode:
			(c as GraphNode).selected = false
	gn.selected = true
	_center_on(id)


func focus_line(line: int) -> void:
	var best := -1
	var best_src := -1
	for id in model.order:
		var src: int = int(model.nodes[id].get("src", -1))
		if src >= 0 and src <= line and src > best_src:
			best = id
			best_src = src
	if best != -1:
		focus_node(best)


func get_issues() -> Array:
	return _issues


func _build_toolbar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)

	var add := MenuButton.new()
	add.text = "Add node"
	add.icon = Style.icon("Add")
	add.flat = false
	add.tooltip_text = "Add a node. With one node selected the new node is wired in behind it."
	_populate_add_menu(add.get_popup())
	add.get_popup().id_pressed.connect(_on_toolbar_add)
	bar.add_child(add)

	_undo_btn = Style.button("", "UndoRedo", "Undo (Ctrl+Z)")
	_undo_btn.flat = true
	_undo_btn.pressed.connect(undo)
	bar.add_child(_undo_btn)
	_redo_btn = Style.button("", "Redo", "Redo (Ctrl+Y)")
	_redo_btn.flat = true
	_redo_btn.pressed.connect(redo)
	bar.add_child(_redo_btn)
	bar.add_child(VSeparator.new())
	var dup := Style.button("", "Duplicate", "Duplicate selected nodes (Ctrl+D)")
	dup.flat = true
	dup.pressed.connect(func(): _on_duplicate())
	bar.add_child(dup)
	var del := Style.button("", "Remove", "Delete selected nodes (Del)")
	del.flat = true
	del.pressed.connect(func(): _on_delete_request(_selected_names()))
	bar.add_child(del)
	bar.add_child(VSeparator.new())
	var arrange := Style.button("Arrange", "AutoLayout", "Re-arrange every node, left to right")
	arrange.flat = true
	arrange.pressed.connect(_arrange)
	bar.add_child(arrange)
	var fit := Style.button("", "CenterView", "Go to Start")
	fit.flat = true
	fit.pressed.connect(_fit_view)
	bar.add_child(fit)
	bar.add_child(VSeparator.new())

	_search = LineEdit.new()
	_search.placeholder_text = "Find node..."
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 150 * Style.scale()
	_search.right_icon = Style.icon("Search")
	_search.text_submitted.connect(_on_search)
	bar.add_child(_search)
	bar.add_child(Style.spacer())

	_problems_btn = Style.button("No problems", "StatusSuccess", "Click to jump to the next problem")
	_problems_btn.flat = true
	_problems_btn.pressed.connect(_goto_next_problem)
	bar.add_child(_problems_btn)
	var snap := CheckBox.new()
	snap.text = "Snap"
	snap.button_pressed = true
	snap.toggled.connect(func(on: bool): _graph.snapping_enabled = on)
	bar.add_child(snap)
	return bar


func _populate_add_menu(pm: PopupMenu) -> void:
	pm.clear()
	for cat in Types.CATEGORIES:
		var cat_id: String = cat[0]
		pm.add_separator(String(cat[1]))
		for k in Types.MENU_ORDER.size():
			var t: String = Types.MENU_ORDER[k]
			if Types.category(t) != cat_id:
				continue
			pm.add_item(Types.title(t), k)
			var ic: Texture2D = Style.icon(String((Types.TYPES[t] as Dictionary).get("icon", "")))
			if ic != null:
				pm.set_item_icon(pm.item_count - 1, ic)


func _push_undo() -> void:
	if _building:
		return
	_undo.append(model.snapshot())
	if _undo.size() > UNDO_LIMIT:
		_undo.pop_front()
	_redo.clear()
	_refresh_toolbar()


func _begin_typing() -> void:
	if not _typing_open:
		_push_undo()
		_typing_open = true
	_typing_timer.start()


func _after_history() -> void:
	_layout_dirty = true
	_rebuild()
	changed.emit()


func _refresh_toolbar() -> void:
	if _undo_btn != null:
		_undo_btn.disabled = _undo.is_empty()
		_redo_btn.disabled = _redo.is_empty()


func _rebuild() -> void:
	if _graph == null:
		return
	_building = true
	var keep_scroll: Vector2 = _graph.scroll_offset
	var keep_selected: Array[int] = _selected_ids()
	_issue_labels.clear()
	for c in _graph.get_children():
		if c is GraphNode:
			_graph.remove_child(c)
			c.queue_free()
	_graph.clear_connections()
	model.auto_layout()

	var start := _make_start()
	_graph.add_child(start)
	for id in model.order:
		_graph.add_child(_make_node(id))
	_rebuild_gen += 1
	_schedule_connection_sync()
	_graph.scroll_offset = keep_scroll
	for id in keep_selected:
		var gn: GraphNode = _node_of(id)
		if gn != null:
			gn.selected = true
	_empty.visible = model.nodes.is_empty() and model.start_out == -1
	_building = false
	_revalidate()
	_refresh_toolbar()


func _schedule_connection_sync() -> void:
	_connections_dirty = true
	if is_inside_tree():
		_sync_connections_after_layout(_rebuild_gen)


func _sync_connections_after_layout(gen: int) -> void:
	for _i in 12:
		await get_tree().process_frame
		if gen != _rebuild_gen or not is_inside_tree() or not is_instance_valid(_graph):
			return
		if not _graph.is_inside_tree() or not _graph.is_visible_in_tree():
			return
		if _all_nodes_laid_out():
			_sync_connections()
			return


func _all_nodes_laid_out() -> bool:
	for c in _graph.get_children():
		if c is GraphNode:
			var gn := c as GraphNode
			if not gn.is_inside_tree() or gn.size.x <= 0.0 or gn.size.y <= 0.0:
				return false
	return true


func _name_of(id: int) -> StringName:
	return StringName("n%d" % id)


func _id_of(node_name: StringName) -> int:
	return String(node_name).substr(1).to_int()


func _node_of(id: int) -> GraphNode:
	return _graph.get_node_or_null(NodePath(String(_name_of(id)))) as GraphNode


func _selected_ids() -> Array[int]:
	var out: Array[int] = []
	if _graph == null:
		return out
	for c in _graph.get_children():
		if c is GraphNode and (c as GraphNode).selected:
			out.append(_id_of(c.name))
	return out


func _selected_names() -> Array:
	var out: Array = []
	for id in _selected_ids():
		out.append(_name_of(id))
	return out


func _sync_connections() -> void:
	if not is_instance_valid(_graph):
		return

	if not _graph.is_inside_tree() or not _graph.is_visible_in_tree() or not _all_nodes_laid_out():
		_connections_dirty = true
		_schedule_connection_sync()
		return

	_connections_dirty = false
	_graph.clear_connections()

	if model.start_out > 0 and model.nodes.has(model.start_out):
		var start_node := _graph.get_node_or_null(
			NodePath(String(_name_of(0)))
		) as GraphNode

		var start_target := _graph.get_node_or_null(
			NodePath(String(_name_of(model.start_out)))
		) as GraphNode

		if start_node != null and start_target != null:
			if start_node.get_output_port_count() > 0:
				if start_target.get_input_port_count() > 0:
					_graph.connect_node(
						_name_of(0), 0,
						_name_of(model.start_out), 0
					)

	for id in model.nodes:
		var outs: Array = model.nodes[id]["out"]

		var source := _graph.get_node_or_null(
			NodePath(String(_name_of(int(id))))
		) as GraphNode

		if source == null:
			continue

		for k in outs.size():
			var target_id: int = int(outs[k])

			if target_id <= 0 or not model.nodes.has(target_id):
				continue

			var target := _graph.get_node_or_null(
				NodePath(String(_name_of(target_id)))
			) as GraphNode

			if target == null:
				continue

			if k >= source.get_output_port_count():
				continue

			if target.get_input_port_count() <= 0:
				continue

			_graph.connect_node(
				_name_of(int(id)), k,
				_name_of(target_id), 0
			)


func _tint_title(gn: GraphNode, category: String) -> void:
	var tint: Color = Style.dim_text()
	match category:
		"dialogue": tint = Style.accent()
		"logic": tint = Style.warning()
		"stage", "audio": tint = Style.success()
		_: tint = Color(0.6, 0.6, 0.65)
	for key in ["titlebar", "titlebar_selected"]:
		var base_sb: StyleBox = _graph.get_theme_stylebox(key, "GraphNode")
		if base_sb is StyleBoxFlat:
			var sb: StyleBoxFlat = (base_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.bg_color = sb.bg_color.lerp(tint, 0.35 if key == "titlebar" else 0.5)
			gn.add_theme_stylebox_override(key, sb)


func _row(gn: GraphNode, ctl: Control, input: bool, output_color: Color = Color(0, 0, 0, 0)) -> void:
	gn.add_child(ctl)
	var idx: int = gn.get_child_count() - 1
	gn.set_slot(idx, input, 0, PORT_COLOR, output_color.a > 0.0, 0, output_color)


func _make_start() -> GraphNode:
	var gn := GraphNode.new()
	gn.name = _name_of(0)
	gn.title = "Start"
	gn.position_offset = model.start_pos
	gn.resizable = false
	gn.custom_minimum_size.x = 150.0
	_tint_title(gn, "flow")
	var l := Label.new()
	l.text = "Begin here"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_row(gn, l, false, PORT_COLOR)
	return gn


func _make_node(id: int) -> GraphNode:
	var n: Dictionary = model.nodes[id]
	var type_name: String = String(n["type"])
	var data: Dictionary = n["data"]
	var gn := GraphNode.new()
	gn.name = _name_of(id)
	gn.title = Types.title(type_name)
	gn.position_offset = n["pos"]
	gn.resizable = false
	gn.custom_minimum_size.x = NODE_WIDTH
	gn.tooltip_text = String((Types.TYPES.get(type_name, {}) as Dictionary).get("tip", ""))
	_tint_title(gn, Types.category(type_name))

	var first := true
	var adv_box: VBoxContainer = null
	var adv_has_value := false
	for f in Types.fields(type_name):
		var fd: Dictionary = f
		var row: Control = _make_field(id, fd, data)
		if bool(fd.get("adv", false)):
			if adv_box == null:
				adv_box = VBoxContainer.new()
				adv_box.visible = false
			adv_box.add_child(row)
			adv_has_value = adv_has_value or data.has(String(fd["k"]))
		else:
			_row(gn, row, first)
			first = false
	if adv_box != null:
		var toggle := Button.new()
		toggle.text = "More"
		toggle.flat = true
		toggle.toggle_mode = true
		toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		toggle.icon = Style.icon("GuiTreeArrowRight")
		toggle.toggled.connect(func(on: bool):
			adv_box.visible = on
			toggle.icon = Style.icon("GuiTreeArrowDown" if on else "GuiTreeArrowRight")
			gn.reset_size())
		_row(gn, toggle, first)
		first = false
		_row(gn, adv_box, false)
		if adv_has_value:
			toggle.button_pressed = true

	match type_name:
		"if":
			_row(gn, _out_label("True", Style.success()), first, Style.success())
			_row(gn, _out_label("False", Style.error()), false, Style.error())
		"choice":
			var opts: Array = data.get("options", [])
			for k in opts.size():
				_row(gn, _option_row(id, k, opts[k]), first, PORT_COLOR)
				first = false
			var add := Style.button("Add option", "Add")
			add.flat = true
			add.pressed.connect(func():
				_push_undo()
				model.add_option(id)
				_rebuild()
				changed.emit())
			_row(gn, add, false)
		"random":
			var targets: Array = data.get("targets", [])
			for k in targets.size():
				_row(gn, _branch_row(id, k), first, PORT_COLOR)
				first = false
			var add_b := Style.button("Add output", "Add")
			add_b.flat = true
			add_b.pressed.connect(func():
				_push_undo()
				model.add_option(id)
				_rebuild()
				changed.emit())
			_row(gn, add_b, false)
		"jump":
			_row(gn, _out_label("Jump to", Color(0, 0, 0, 0)), first, PORT_COLOR)
		"end":
			_row(gn, _out_label("Dialogue ends", Color(0, 0, 0, 0)), first)
		_:
			if DialogueGraphModel.FLOW_TYPES.has(type_name):
				_row(gn, _out_label("Next", Color(0, 0, 0, 0)), first, PORT_COLOR)

	var problem := Label.new()
	problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	problem.visible = false
	gn.add_child(problem)
	gn.set_slot(gn.get_child_count() - 1, false, 0, PORT_COLOR, false, 0, PORT_COLOR)
	_issue_labels[id] = problem
	return gn


func _out_label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if col.a > 0.0:
		l.add_theme_color_override("font_color", col)
	return l


func _option_row(id: int, index: int, option: Dictionary) -> Control:
	var hb := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = String(option.get("text", ""))
	le.placeholder_text = "Option text"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_changed.connect(func(t: String):
		_begin_typing()
		var opts: Array = model.nodes[id]["data"]["options"]
		(opts[index] as Dictionary)["text"] = t
		model.touch(id)
		_content_changed())
	hb.add_child(le)
	var cond := LineEdit.new()
	cond.text = String(option.get("cond", ""))
	cond.placeholder_text = "if..."
	cond.tooltip_text = "Optional condition: the option is only offered when it is true (e.g. gold >= 5)."
	cond.custom_minimum_size.x = 64 * Style.scale()
	cond.text_changed.connect(func(t: String):
		_begin_typing()
		var opts: Array = model.nodes[id]["data"]["options"]
		if t.strip_edges() == "":
			(opts[index] as Dictionary).erase("cond")
		else:
			(opts[index] as Dictionary)["cond"] = t.strip_edges()
		model.touch(id)
		_content_changed())
	hb.add_child(cond)
	hb.add_child(_remove_button(id, index))
	return hb


func _branch_row(id: int, index: int) -> Control:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = "Branch %d" % (index + 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(l)
	hb.add_child(_remove_button(id, index))
	return hb


func _remove_button(id: int, index: int) -> Button:
	var b := Style.button("", "Remove", "Remove this exit")
	b.flat = true
	b.pressed.connect(func():
		_push_undo()
		model.remove_option(id, index)
		_rebuild()
		changed.emit())
	return b


func _make_field(id: int, f: Dictionary, data: Dictionary) -> Control:
	var key: String = String(f["k"])
	var kind: String = String(f.get("kind", "line"))
	var lab_text: String = String(f.get("label", ""))
	var editor: Control
	match kind:
		"text":
			var te := TextEdit.new()
			te.custom_minimum_size = Vector2(0, 66 * Style.scale())
			te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			te.placeholder_text = "Text..."
			te.text = String(data.get(key, ""))
			te.text_changed.connect(func(): _set_value(id, key, te.text))
			return te
		"readonly":
			var rl := Label.new()
			rl.text = String(data.get(key, ""))
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_color_override("font_color", Style.dim_text())
			return rl
		"bool":
			var cb := CheckBox.new()
			cb.button_pressed = bool(data.get(key, false))
			cb.toggled.connect(func(on: bool):
				_push_undo()
				if key == "noprefix" and not on:
					model.remove_field(id, key)
				else:
					model.set_field(id, key, on)
				_content_changed())
			editor = cb
		"enum":
			var ob := OptionButton.new()
			var values: Array = f.get("values", [])
			var labels: Array = f.get("labels", values)
			for i in values.size():
				ob.add_item(String(labels[i]))
			var cur: String = String(data.get(key, ""))
			ob.select(maxi(values.find(cur), 0))
			ob.item_selected.connect(func(i: int):
				_push_undo()
				if String(values[i]) == "" and bool(f.get("optional", key != "op")):
					model.remove_field(id, key)
				else:
					model.set_field(id, key, values[i])
				_content_changed())
			editor = ob
		"float", "optnum":
			var le := LineEdit.new()
			le.text = str(data.get(key, "")) if data.has(key) else ""
			le.placeholder_text = "none" if kind == "optnum" else "0"
			le.text_changed.connect(func(t: String):
				_begin_typing()
				if t.strip_edges() == "" and kind == "optnum":
					model.remove_field(id, key)
				elif t.strip_edges().is_valid_float():
					model.set_field(id, key, t.strip_edges().to_float())
				_content_changed())
			editor = le
		"value":
			var le_v := LineEdit.new()
			le_v.text = _value_text(data.get(key, 0))
			le_v.placeholder_text = String(f.get("hint", ""))
			le_v.text_changed.connect(func(t: String): _set_value(id, key, DialogueParser.to_value(t.strip_edges())))
			editor = le_v
		"condition":
			var le_c := LineEdit.new()
			le_c.text = DialogueGraphModel.format_condition(data)
			le_c.placeholder_text = String(f.get("hint", ""))
			le_c.text_changed.connect(func(t: String):
				_begin_typing()
				var parsed: Dictionary = DialogueParser.parse_condition(t)
				var d: Dictionary = model.nodes[id]["data"]
				for k in ["var", "op", "value", "expr"]:
					d.erase(k)
				d.merge(parsed, true)
				model.touch(id)
				_content_changed())
			editor = le_c
		"args":
			var le_a := LineEdit.new()
			le_a.text = " ".join(PackedStringArray(_strings(data.get(key, []))))
			le_a.placeholder_text = String(f.get("hint", ""))
			le_a.text_changed.connect(func(t: String):
				var parts: Array = []
				for p in t.split(" ", false):
					parts.append(String(p))
				_set_value(id, key, parts))
			editor = le_a
		_:
			var le_l := LineEdit.new()
			le_l.text = String(data.get(key, ""))
			le_l.placeholder_text = String(f.get("hint", ""))
			le_l.text_changed.connect(func(t: String): _set_text_value(id, key, t, f))
			editor = le_l
			if bool(f.get("speakers", false)) or bool(f.get("moods", false)):
				var hb := HBoxContainer.new()
				le_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				hb.add_child(le_l)
				hb.add_child(_picker_button(id, key, le_l, bool(f.get("moods", false))))
				editor = hb
	var row := HBoxContainer.new()
	if lab_text != "":
		var l := Label.new()
		l.text = lab_text
		l.custom_minimum_size.x = 62 * Style.scale()
		row.add_child(l)
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(editor)
	return row


func _picker_button(id: int, key: String, line: LineEdit, moods: bool) -> MenuButton:
	var mb := MenuButton.new()
	mb.flat = true
	mb.icon = Style.icon("GuiOptionArrow")
	mb.tooltip_text = "Pick a mood" if moods else "Pick a character"
	mb.about_to_popup.connect(func():
		var pm: PopupMenu = mb.get_popup()
		pm.clear()
		var names: Array = _mood_names(id) if moods else _speaker_names()
		if names.is_empty():
			pm.add_item("(none known yet)")
			pm.set_item_disabled(0, true)
		for i in names.size():
			pm.add_item(String(names[i]), i)
		for conn in pm.id_pressed.get_connections():
			pm.id_pressed.disconnect(conn["callable"])
		pm.id_pressed.connect(func(i: int):
			line.text = String(names[i])
			_set_text_value(id, key, line.text, {})))
	return mb


func _speaker_names() -> Array:
	var out: Array = []
	for k in _speakers:
		out.append((_speakers[k] as DialogueSpeaker).display_name)
	out.sort()
	return out


func _mood_names(id: int) -> Array:
	var data: Dictionary = model.nodes[id]["data"]
	var who: String = String(data.get("speaker", data.get("name", ""))).to_lower()
	var out: Array = []
	var sp: DialogueSpeaker = _speakers.get(who, null) as DialogueSpeaker
	if sp != null:
		for mood in sp.portraits:
			if not String(mood).ends_with("_talk"):
				out.append(String(mood))
	return out


static func _strings(v: Variant) -> Array:
	var out: Array = []
	for x in (v as Array):
		out.append(str(x))
	return out


static func _value_text(v: Variant) -> String:
	if v is String:
		return "\"%s\"" % v
	if v is bool:
		return "true" if v else "false"
	return str(v)


func _set_text_value(id: int, key: String, text: String, f: Dictionary) -> void:
	_begin_typing()
	if text == "" and bool(f.get("optional", key == "mood")):
		model.remove_field(id, key)
	else:
		model.set_field(id, key, text)
	_content_changed()


func _set_value(id: int, key: String, value: Variant) -> void:
	_begin_typing()
	model.set_field(id, key, value)
	_content_changed()


func _content_changed() -> void:
	_validate_timer.start()
	_refresh_toolbar()
	changed.emit()


func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, _to_port: int) -> void:
	var a: int = _id_of(from_node)
	var b: int = _id_of(to_node)
	if b <= 0 or a == b:
		return
	if a != 0 and not model.nodes.has(a):
		return
	if not model.nodes.has(b):
		return
	_push_undo()
	model.connect_port(a, from_port, b)
	_sync_connections()
	_revalidate()
	changed.emit()


func _on_disconnection_request(from_node: StringName, from_port: int, _to_node: StringName, _to_port: int) -> void:
	_push_undo()
	model.connect_port(_id_of(from_node), from_port, -1)
	_sync_connections()
	_revalidate()
	changed.emit()


func _on_connection_to_empty(from_node: StringName, from_port: int, release_position: Vector2) -> void:
	_pending = {"from": _id_of(from_node), "port": from_port}
	_open_add_menu(release_position)


func _on_popup_request(at_position: Vector2) -> void:
	_pending = {}
	_open_add_menu(at_position)


func _safe_zoom() -> float:
	return maxf(_graph.zoom, 0.001)


func _open_add_menu(local_pos: Vector2) -> void:
	_menu_pos = (_graph.scroll_offset + local_pos) / _safe_zoom()
	_add_menu.popup(Rect2i(Vector2i(_graph.get_screen_position() + local_pos), Vector2i.ZERO))


func _on_add_menu(menu_id: int) -> void:
	_create_node(Types.MENU_ORDER[menu_id], _menu_pos, _pending)
	_pending = {}


func _on_toolbar_add(menu_id: int) -> void:
	var sel: Array[int] = _selected_ids()
	var type_name: String = Types.MENU_ORDER[menu_id]
	if sel.size() == 1:
		var gn: GraphNode = _node_of(sel[0])
		var at: Vector2 = Vector2(0, 0)
		if gn != null:
			at = gn.position_offset + Vector2(gn.size.x + 60.0, 0)
		_create_node(type_name, at, {}, sel[0])
	else:
		_create_node(type_name, (_graph.scroll_offset + _graph.size * 0.4) / _safe_zoom(), {})


func _create_node(type_name: String, at: Vector2, pending: Dictionary, after: int = -2) -> void:
	_push_undo()
	var snapped_at: Vector2 = at.snapped(Vector2(_graph.snapping_distance, _graph.snapping_distance)) if _graph.snapping_enabled else at
	var id: int = model.new_node(type_name, Types.default_data(type_name), after, snapped_at)
	if not pending.is_empty():
		model.connect_port(int(pending["from"]), int(pending["port"]), id)
	_layout_dirty = true
	_rebuild()
	focus_node(id)
	changed.emit()


func _on_delete_request(names: Array) -> void:
	var ids: Array[int] = []
	for nm in names:
		var i: int = _id_of(StringName(nm))
		if i > 0 and model.nodes.has(i):
			ids.append(i)
	if ids.is_empty():
		return
	_push_undo()
	for i in ids:
		model.delete_node(i)
	_layout_dirty = true
	_rebuild()
	changed.emit()


func _on_copy() -> void:
	_clipboard = model.extract(_selected_ids())
	_paste_count = 0


func _on_paste() -> void:
	if _clipboard.is_empty():
		return
	_paste_count += 1
	_insert_blob(_clipboard, Vector2(40, 40) * _paste_count)


func _on_duplicate() -> void:
	var sel: Array[int] = _selected_ids()
	if sel.is_empty():
		return
	_insert_blob(model.extract(sel), Vector2(40, 40))


func _insert_blob(blob: Dictionary, offset: Vector2) -> void:
	_push_undo()
	var created: Array[int] = model.insert(blob, offset)
	_layout_dirty = true
	_rebuild()
	for c in _graph.get_children():
		if c is GraphNode:
			(c as GraphNode).selected = false
	for id in created:
		var gn: GraphNode = _node_of(id)
		if gn != null:
			gn.selected = true
	changed.emit()


func _on_end_move() -> void:
	for c in _graph.get_children():
		if not (c is GraphNode):
			continue
		var id: int = _id_of(c.name)
		var p: Vector2 = (c as GraphNode).position_offset
		if id == 0:
			model.start_pos = p
		elif model.nodes.has(id):
			model.nodes[id]["pos"] = p
			model.nodes[id]["has_pos"] = true
	_layout_dirty = true
	changed.emit()


func _arrange() -> void:
	_push_undo()
	model.auto_layout(true)
	_layout_dirty = true
	_rebuild()
	_fit_view()
	changed.emit()


func _fit_view() -> void:
	if _graph == null or not is_instance_valid(_graph):
		return
	if not _graph.is_inside_tree():
		_fit_pending = true
		return
	_graph.zoom = clampf(1.0, _graph.zoom_min, _graph.zoom_max)
	_graph.scroll_offset = model.start_pos * _graph.zoom - Vector2(80, 80)


func _center_on(id: int) -> void:
	var gn: GraphNode = _node_of(id)
	if gn != null:
		_graph.scroll_offset = gn.position_offset * _graph.zoom - _graph.size * 0.5 + gn.size * 0.5 * _graph.zoom


func _on_search(query: String) -> void:
	var q: String = query.strip_edges().to_lower()
	_search_hits.clear()
	if q == "":
		return
	for id in model.order:
		if Types.search_text(model.nodes[id]).contains(q):
			_search_hits.append(id)
	if _search_hits.is_empty():
		_search.add_theme_color_override("font_color", Style.error())
		return
	_search.remove_theme_color_override("font_color")
	_search_index = (_search_index + 1) % _search_hits.size()
	focus_node(_search_hits[_search_index])


func _revalidate() -> void:
	_issues = model.validate(_speakers)
	for id in _issue_labels:
		var l: Label = _issue_labels[id]
		if is_instance_valid(l):
			l.visible = false
	var worst: Dictionary = {}
	for issue in _issues:
		var i: int = int(issue["node"])
		var sev := String(issue["severity"])
		if sev == "info":
			continue
		var l2: Label = _issue_labels.get(i, null) as Label
		if l2 == null or not is_instance_valid(l2):
			continue
		if not worst.has(i) or sev == "error":
			worst[i] = issue
	for i in worst:
		var l3: Label = _issue_labels[i]
		var is_err: bool = String(worst[i]["severity"]) == "error"
		l3.text = String(worst[i]["message"])
		l3.add_theme_color_override("font_color", Style.error() if is_err else Style.warning())
		l3.visible = true
		(l3.get_parent() as GraphNode).reset_size()
	var count: int = 0
	var errors: int = 0
	for issue in _issues:
		if String(issue["severity"]) != "info":
			count += 1
		if String(issue["severity"]) == "error":
			errors += 1
	if _problems_btn != null:
		_problems_btn.text = "%d problem%s" % [count, "" if count == 1 else "s"] if count > 0 else "No problems"
		_problems_btn.icon = Style.icon("StatusError" if errors > 0 else ("StatusWarning" if count > 0 else "StatusSuccess"))
	issues_changed.emit(_issues)


func _goto_next_problem() -> void:
	var ids: Array[int] = []
	for issue in _issues:
		if String(issue["severity"]) != "info" and not ids.has(int(issue["node"])):
			ids.append(int(issue["node"]))
	if ids.is_empty():
		return
	var cur: int = _selected_ids()[0] if not _selected_ids().is_empty() else -1
	var at: int = ids.find(cur)
	focus_node(ids[(at + 1) % ids.size()])
