@tool
extends VBoxContainer

const CodeScript := preload("dialogue_code_editor.gd")
const Linter := preload("dialogue_linter.gd")
const GraphView := preload("graph/dialogue_graph_view.gd")
const Style := preload("ds_style.gd")

enum Kind { FILE, RESOURCE }
enum Mode { TEXT, GRAPH }

signal changed(view: Control)
signal linted(view: Control, result: Dictionary)
signal action_requested(action: String)
signal mode_changed(view: Control)
signal problem(message: String)

var path: String = ""
var kind: Kind = Kind.FILE
var resource: DialogueScript
var saved_text: String = ""
var last_result: Dictionary = {}
var context_provider: Callable

var mode: Mode = Mode.TEXT
var graph: GraphView
var code: CodeEdit
var _mode_text: Button
var _mode_graph: Button
var _mode_note: Label
var _lint_timer: Timer
var _find_bar: HBoxContainer
var _find_edit: LineEdit
var _replace_edit: LineEdit
var _replace_row: HBoxContainer
var _case_check: CheckBox
var _count_label: Label
var _was_dirty := false
var _text_hash := 0
var _text_vars: Array = []
var _text_labels: Array = []
var _asset_cache: Dictionary = {}


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_mode_bar()
	_build_find_bar()

	code = CodeScript.new()
	add_child(code)
	code.text_changed.connect(_on_text_changed)
	code.action_requested.connect(func(a: String): action_requested.emit(a))
	code.completion_provider = completion_data

	_lint_timer = Timer.new()
	_lint_timer.one_shot = true
	_lint_timer.wait_time = 0.35
	_lint_timer.timeout.connect(lint_now)
	add_child(_lint_timer)


func _build_mode_bar() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	add_child(bar)
	var group := ButtonGroup.new()
	_mode_text = Style.button("Text", "Script", "Write the dialogue as text")
	_mode_graph = Style.button("Graph", "GraphEdit", "Build the dialogue visually. Your text, comments and unknown lines are preserved.")
	for b in [_mode_text, _mode_graph]:
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		bar.add_child(b)
	_mode_text.button_pressed = true
	_mode_text.pressed.connect(func(): set_mode(Mode.TEXT))
	_mode_graph.pressed.connect(func(): set_mode(Mode.GRAPH))
	_mode_note = Style.note("")
	_mode_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	_mode_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(_mode_note)


func set_mode(new_mode: Mode) -> bool:
	if new_mode == mode:
		return true
	if new_mode == Mode.GRAPH:
		if graph == null:
			graph = GraphView.new()
			graph.changed.connect(_on_graph_changed)
			graph.issues_changed.connect(_on_graph_issues)
			add_child(graph)
		graph.set_speakers(_known_speakers())
		graph.load_text(code.text)
		code.hide()
		_find_bar.hide()
		graph.show()
		graph.set_graph_active(true)
		mode = Mode.GRAPH
		_mode_note.text = "Positions are saved as a comment at the end of the file"
	else:
		if not _commit_graph_to_code():
			_mode_graph.button_pressed = true
			return false
		graph.set_graph_active(false)
		graph.hide()
		code.show()
		mode = Mode.TEXT
		_mode_note.text = ""
		lint_now()
	_mode_text.set_pressed_no_signal(mode == Mode.TEXT)
	_mode_graph.set_pressed_no_signal(mode == Mode.GRAPH)
	mode_changed.emit(self)
	return true


func _commit_graph_to_code() -> bool:
	if graph == null or not graph.is_dirty():
		return true
	var res: Dictionary = graph.serialize()
	if not bool(res["ok"]):
		problem.emit("The graph could not be converted to text safely, so your text was left unchanged. (%s)" % String(res["error"]))
		return false
	var new_text: String = String(res["text"])
	if new_text != code.text:
		code.begin_complex_operation()
		code.select_all()
		code.insert_text_at_caret(new_text)
		code.end_complex_operation()
		code.deselect()
		code.set_caret_line(0)
	return true


func _on_graph_changed() -> void:
	changed.emit(self)


func _on_graph_issues(issues: Array) -> void:
	var diag: Array = []
	for i in issues:
		diag.append({"line": -1, "node": int(i["node"]), "severity": String(i["severity"]), "message": String(i["message"])})
	last_result["diagnostics"] = diag
	linted.emit(self, last_result)


func _known_speakers() -> Dictionary:
	var ctx: Dictionary = context_provider.call() if context_provider.is_valid() else {}
	var speakers: Dictionary = (ctx.get("speakers", {}) as Dictionary).duplicate()
	if resource != null:
		for sp in resource.speakers:
			if sp != null:
				speakers[sp.get_key()] = sp
	return speakers


func undo() -> void:
	if mode == Mode.GRAPH and graph != null:
		graph.undo()
	else:
		code.undo()


func redo() -> void:
	if mode == Mode.GRAPH and graph != null:
		graph.redo()
	else:
		code.redo()


func goto_problem(where: Dictionary) -> void:
	if mode == Mode.GRAPH and graph != null and where.has("node"):
		graph.focus_node(int(where["node"]))
	elif int(where.get("line", -1)) >= 0:
		goto_line(int(where["line"]))


func _build_find_bar() -> void:
	_find_bar = HBoxContainer.new()
	_find_bar.hide()
	add_child(_find_bar)
	_find_edit = LineEdit.new()
	_find_edit.placeholder_text = "Find"
	_find_edit.custom_minimum_size.x = 180
	_find_edit.clear_button_enabled = true
	_find_edit.text_changed.connect(func(_t: String): _find_next(false, true))
	_find_edit.text_submitted.connect(func(_t: String): _find_next(false))
	_find_bar.add_child(_find_edit)
	var prev := Button.new()
	prev.text = "<"
	prev.tooltip_text = "Previous match"
	prev.pressed.connect(_find_next.bind(true))
	_find_bar.add_child(prev)
	var next := Button.new()
	next.text = ">"
	next.tooltip_text = "Next match"
	next.pressed.connect(_find_next.bind(false))
	_find_bar.add_child(next)
	_case_check = CheckBox.new()
	_case_check.text = "Match case"
	_find_bar.add_child(_case_check)
	_replace_row = HBoxContainer.new()
	_replace_row.hide()
	_find_bar.add_child(_replace_row)
	_replace_edit = LineEdit.new()
	_replace_edit.placeholder_text = "Replace with"
	_replace_edit.custom_minimum_size.x = 160
	_replace_row.add_child(_replace_edit)
	var rep := Button.new()
	rep.text = "Replace"
	rep.pressed.connect(_replace_one)
	_replace_row.add_child(rep)
	var rep_all := Button.new()
	rep_all.text = "Replace all"
	rep_all.pressed.connect(_replace_all)
	_replace_row.add_child(rep_all)
	_count_label = Label.new()
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find_bar.add_child(_count_label)
	var close := Button.new()
	close.text = "x"
	close.flat = true
	close.pressed.connect(func(): _find_bar.hide(); code.grab_focus())
	_find_bar.add_child(close)


func setup(p_text: String, p_path: String, p_kind: Kind, p_resource: DialogueScript = null) -> void:
	path = p_path
	kind = p_kind
	resource = p_resource
	code.text = p_text
	code.clear_undo_history()
	saved_text = p_text
	_was_dirty = false
	lint_now()


func get_text() -> String:
	if mode == Mode.GRAPH:
		_commit_graph_to_code()
	return code.text


func is_dirty() -> bool:
	if mode == Mode.GRAPH and graph != null and graph.is_dirty():
		return true
	return code.text != saved_text


func display_name() -> String:
	return path.get_file() if path != "" else "untitled.dlg"


func get_labels() -> Array:
	return (last_result.get("labels", {}) as Dictionary).keys()


func _on_text_changed() -> void:
	_lint_timer.start()
	var dirty := is_dirty()
	if dirty != _was_dirty:
		_was_dirty = dirty
	changed.emit(self)


func lint_now() -> void:
	var ctx: Dictionary = context_provider.call() if context_provider.is_valid() else {}
	if resource != null and not resource.speakers.is_empty():
		var merged: Dictionary = (ctx.get("speakers", {}) as Dictionary).duplicate()
		for s in resource.speakers:
			if s != null:
				merged[s.get_key()] = s
		ctx["speakers"] = merged
	if mode == Mode.GRAPH:
		if graph != null:
			graph.set_speakers(_known_speakers())
		return
	last_result = Linter.lint(code.text, ctx)
	code.mark_diagnostics(last_result["diagnostics"])
	linted.emit(self, last_result)


func completion_data() -> Dictionary:
	var ctx: Dictionary = context_provider.call() if context_provider.is_valid() else {}
	var speakers: Dictionary = ctx.get("speakers", {})
	if resource != null:
		speakers = speakers.duplicate()
		for s in resource.speakers:
			if s != null:
				speakers[s.get_key()] = s
	var names: Array = []
	for key in speakers:
		names.append((speakers[key] as DialogueSpeaker).display_name)

	_refresh_text_names()
	var vars := {}
	for v in ctx.get("known_vars", []):
		vars[String(v)] = true
	for v in _text_vars:
		vars[v] = true

	var moods := func(who: String) -> Array:
		var out: Array = []
		var sp: DialogueSpeaker = speakers.get(who.to_lower(), null)
		if sp != null:
			for mood in sp.portraits:
				if not String(mood).ends_with("_talk"):
					out.append(String(mood))
		return out

	return {
		"speakers": names,
		"labels": _text_labels,
		"variables": vars.keys(),
		"themes": ctx.get("theme_names", []),
		"moods": moods,
		"backgrounds": _asset_names(DialogueSettings.KEY_BACKGROUND_FOLDER, ["png", "jpg", "jpeg", "webp"]),
		"music": _asset_names(DialogueSettings.KEY_MUSIC_FOLDER, ["ogg", "wav", "mp3"]),
		"sounds": _asset_names(DialogueSettings.KEY_SFX_FOLDER, ["ogg", "wav", "mp3"]),
	}


func _refresh_text_names() -> void:
	var text_hash := code.text.hash()
	if text_hash == _text_hash:
		return
	_text_hash = text_hash
	var vars := {}
	var var_re := RegEx.new()
	var_re.compile("(?:@set|@calc)\\s+([A-Za-z_]\\w*)|\\{\\$([A-Za-z_]\\w*)\\}")
	for m in var_re.search_all(code.text):
		vars[m.get_string(1) if m.get_string(1) != "" else m.get_string(2)] = true
	_text_vars = vars.keys()
	var labels := {}
	var label_re := RegEx.new()
	label_re.compile("(?m)^\\s*~\\s*([^\\s]+)")
	for m in label_re.search_all(code.text):
		labels[m.get_string(1)] = true
	_text_labels = labels.keys()


func _asset_names(setting_key: String, extensions: Array) -> Array:
	var cached: Array = _asset_cache.get(setting_key, [])
	if not cached.is_empty() and Time.get_ticks_msec() - int(cached[0]) < 3000:
		return cached[1]
	var found := {}
	var dir := DirAccess.open(String(DialogueSettings.get_value(setting_key)))
	if dir != null:
		for file in dir.get_files():
			if file.get_extension().to_lower() in extensions:
				found[file.get_basename()] = true
	var names: Array = found.keys()
	names.sort()
	_asset_cache[setting_key] = [Time.get_ticks_msec(), names]
	return names


func save() -> int:
	if path == "":
		return ERR_FILE_BAD_PATH
	return write_to(path)


func write_to(target: String) -> int:
	if mode == Mode.GRAPH and not _commit_graph_to_code():
		return ERR_INVALID_DATA
	var text := code.text
	var is_resource := target.ends_with(".tres") or target.ends_with(".res")
	if is_resource:
		var res: DialogueScript = resource if (resource != null and target == path) else DialogueScript.new()
		res.text = text
		var err := ResourceSaver.save(res, target)
		if err != OK:
			return err
		resource = res
		kind = Kind.RESOURCE
		EditorInterface.get_resource_filesystem().update_file(target)
	else:
		var f := FileAccess.open(target, FileAccess.WRITE)
		if f == null:
			return FileAccess.get_open_error()
		f.store_string(text)
		f.close()
		kind = Kind.FILE
		resource = null
	path = target
	saved_text = text
	_was_dirty = false
	if mode == Mode.GRAPH and graph != null:
		graph.load_text(text)
	changed.emit(self)
	return OK


func goto_line(line: int) -> void:
	if mode == Mode.GRAPH and graph != null:
		graph.focus_line(line)
	else:
		code.goto_line(line)


func show_find(with_replace: bool = false) -> void:
	_find_bar.show()
	_replace_row.visible = with_replace
	if code.has_selection():
		_find_edit.text = code.get_selected_text().get_slice("\n", 0)
	_find_edit.grab_focus()
	_find_edit.select_all()
	_update_count()


func _flags(backwards: bool) -> int:
	var f := 0
	if _case_check.button_pressed:
		f |= TextEdit.SEARCH_MATCH_CASE
	if backwards:
		f |= TextEdit.SEARCH_BACKWARDS
	return f


func _find_next(backwards: bool, from_start: bool = false) -> void:
	var q := _find_edit.text
	_update_count()
	if q == "":
		return
	var line := code.get_caret_line()
	var col := code.get_caret_column()
	if code.has_selection():
		if backwards or from_start:
			line = code.get_selection_from_line()
			col = code.get_selection_from_column()
		else:
			line = code.get_selection_to_line()
			col = code.get_selection_to_column()
	var r := code.search(q, _flags(backwards), line, col)
	if r.x == -1:
		var last := code.get_line_count() - 1
		r = code.search(q, _flags(backwards), last if backwards else 0, code.get_line(last).length() if backwards else 0)
	if r.x != -1:
		code.select(r.y, r.x, r.y, r.x + q.length())
		code.center_viewport_to_caret()


func _selection_matches() -> bool:
	if not code.has_selection():
		return false
	var a := code.get_selected_text()
	var b := _find_edit.text
	return a == b if _case_check.button_pressed else a.to_lower() == b.to_lower()


func _replace_one() -> void:
	if _find_edit.text == "":
		return
	if not _selection_matches():
		_find_next(false)
		return
	code.begin_complex_operation()
	code.delete_selection()
	code.insert_text_at_caret(_replace_edit.text)
	code.end_complex_operation()
	_find_next(false)


func _replace_all() -> void:
	var q := _find_edit.text
	if q == "":
		return
	var count := 0
	code.begin_complex_operation()
	var line := 0
	var col := 0
	while count < 10000:
		var r := code.search(q, _flags(false) , line, col)
		if r.x == -1:
			break
		code.select(r.y, r.x, r.y, r.x + q.length())
		code.delete_selection()
		code.insert_text_at_caret(_replace_edit.text)
		line = code.get_caret_line()
		col = code.get_caret_column()
		count += 1
	code.end_complex_operation()
	_count_label.text = "%d replaced" % count


func _update_count() -> void:
	var q := _find_edit.text
	if q == "":
		_count_label.text = ""
		return
	var hay := code.text if _case_check.button_pressed else code.text.to_lower()
	var needle := q if _case_check.button_pressed else q.to_lower()
	_count_label.text = "%d matches" % hay.count(needle)
