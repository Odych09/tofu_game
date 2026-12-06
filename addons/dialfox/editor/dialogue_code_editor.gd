@tool
extends CodeEdit

const Highlighter := preload("dialogue_highlighter.gd")
const Completer := preload("dialogue_completer.gd")
const Style := preload("ds_style.gd")

signal action_requested(action: String)

var completion_provider: Callable

var auto_popup: bool = true

var _highlighter: Highlighter
var _request_queued := false
var _applying := false
var _quiet_until_frame := -1
var _last_hint := ""
var _marker_gutter := -1
var _marked_lines: Array[int] = []


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	gutters_draw_line_numbers = true
	gutters_zero_pad_line_numbers = false
	draw_tabs = true
	highlight_current_line = true
	highlight_all_occurrences = true
	caret_blink = true
	minimap_draw = true
	indent_use_spaces = false
	auto_brace_completion_enabled = true
	auto_brace_completion_pairs = {"[": "]", "{": "}", "(": ")"}
	delimiter_comments = ["#"]
	scroll_smooth = true
	code_completion_enabled = true
	auto_popup = bool(DialogueSettings.get_value(DialogueSettings.KEY_AUTO_COMPLETE))
	code_completion_prefixes = ["@", "{", "[", "(", ">", "$", "/"] if auto_popup else []
	text_changed.connect(_on_typed)
	caret_changed.connect(_update_hint)

	_highlighter = Highlighter.new()
	_highlighter.refresh_colors()
	syntax_highlighter = _highlighter

	_marker_gutter = get_gutter_count()
	add_gutter(_marker_gutter)
	set_gutter_type(_marker_gutter, TextEdit.GUTTER_TYPE_ICON)
	set_gutter_width(_marker_gutter, 22)
	set_gutter_draw(_marker_gutter, true)

	var theme := EditorInterface.get_editor_theme()
	if theme.has_font("source", "EditorFonts"):
		add_theme_font_override("font", theme.get_font("source", "EditorFonts"))
	if theme.has_font_size("source_size", "EditorFonts"):
		add_theme_font_size_override("font_size", theme.get_font_size("source_size", "EditorFonts"))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var ctrl := key.is_command_or_control_pressed()
	var handled := true
	if ctrl and key.keycode == KEY_S:
		action_requested.emit("save_as" if key.shift_pressed else "save")
	elif ctrl and key.keycode == KEY_F:
		action_requested.emit("find")
	elif ctrl and key.keycode == KEY_H:
		action_requested.emit("replace")
	elif ctrl and key.keycode == KEY_G:
		action_requested.emit("goto")
	elif ctrl and key.keycode == KEY_SLASH:
		toggle_comment()
	elif key.keycode == KEY_F5:
		action_requested.emit("play")
	else:
		handled = false
	if handled:
		accept_event()


func mark_diagnostics(diagnostics: Array) -> void:
	for l in _marked_lines:
		if l < get_line_count():
			set_line_background_color(l, Color(0, 0, 0, 0))
			set_line_gutter_icon(l, _marker_gutter, null)
	_marked_lines.clear()

	var worst := {}
	for d in diagnostics:
		var rank := 2 if d["severity"] == "error" else (1 if d["severity"] == "warning" else 0)
		var ln := int(d["line"])
		if rank > 0 and ln < get_line_count() and rank > int(worst.get(ln, 0)):
			worst[ln] = rank
	var theme := EditorInterface.get_editor_theme()
	for ln in worst:
		var is_error: bool = worst[ln] == 2
		set_line_background_color(ln, Color(1.0, 0.25, 0.25, 0.16) if is_error else Color(1.0, 0.8, 0.2, 0.10))
		var icon_name := "StatusError" if is_error else "StatusWarning"
		if theme.has_icon(icon_name, "EditorIcons"):
			set_line_gutter_icon(ln, _marker_gutter, theme.get_icon(icon_name, "EditorIcons"))
		_marked_lines.append(ln)


func toggle_comment() -> void:
	var from_line := get_caret_line()
	var to_line := from_line
	if has_selection():
		from_line = get_selection_from_line()
		to_line = get_selection_to_line()
		if get_selection_to_column() == 0 and to_line > from_line:
			to_line -= 1
	var all_commented := true
	for l in range(from_line, to_line + 1):
		var t := get_line(l).strip_edges()
		if t != "" and not t.begins_with("#"):
			all_commented = false
	begin_complex_operation()
	for l in range(from_line, to_line + 1):
		var text := get_line(l)
		if text.strip_edges() == "":
			continue
		if all_commented:
			var at := text.find("#")
			var cut := 2 if text.substr(at + 1, 1) == " " else 1
			set_line(l, text.substr(0, at) + text.substr(at + cut))
		else:
			set_line(l, "# " + text)
	end_complex_operation()


func insert_block(text: String) -> void:
	begin_complex_operation()
	if has_selection():
		delete_selection()
	var line := get_caret_line()
	if get_line(line).strip_edges() != "":
		set_caret_column(get_line(line).length())
		text = "\n" + text
	insert_text_at_caret(text)
	end_complex_operation()
	grab_focus()


func wrap_or_insert(open: String, close: String) -> void:
	begin_complex_operation()
	if has_selection():
		var selected := get_selected_text()
		delete_selection()
		insert_text_at_caret(open + selected + close)
	else:
		insert_text_at_caret(open + close)
		set_caret_column(get_caret_column() - close.length())
	end_complex_operation()
	grab_focus()


func goto_line(line: int) -> void:
	line = clampi(line, 0, get_line_count() - 1)
	set_caret_line(line)
	set_caret_column(0)
	center_viewport_to_caret()
	grab_focus()


func _request_code_completion(_force: bool) -> void:
	var data: Dictionary = completion_provider.call() if completion_provider.is_valid() else {}
	data["speaker"] = _speaker_of_line()
	var items: Array = Completer.suggest(_text_before_caret(), data)
	if items.is_empty():
		cancel_code_completion()
		return
	var color := Color.WHITE if Style.is_dark() else Color(0.12, 0.12, 0.14)
	for item in items:
		add_code_completion_option(_kind_of(item["kind"]), item["label"], item["insert"], color, _icon_of(item["kind"]), item)
	update_code_completion_options(true)


func _confirm_code_completion(replace: bool) -> void:
	var index := get_code_completion_selected_index()
	if index < 0:
		return
	var option := get_code_completion_option(index)
	cancel_code_completion()
	var item: Variant = option.get("default_value", {})
	_apply_suggestion(item if item is Dictionary else {}, String(option.get("insert_text", "")), replace)


func _apply_suggestion(item: Dictionary, insert: String, replace: bool) -> void:
	var line := get_caret_line()
	var caret := get_caret_column()
	var text := get_line(line)
	var from := clampi(int(item.get("from", caret)), 0, caret)
	var to := caret
	if replace:
		while to < text.length() and Completer.is_word_char(text.substr(to, 1)):
			to += 1

	_applying = true
	_quiet_until_frame = Engine.get_process_frames() + 2
	begin_complex_operation()
	if to > from:
		remove_text(line, from, line, to)
	set_caret_line(line)
	set_caret_column(from)
	insert_text_at_caret(insert)

	var pair := String(item.get("pair", ""))
	var finish := String(item.get("finish", ""))
	if pair != "":
		_step_over("]", true)
		var closing := "[/%s]" % pair
		insert_text_at_caret(closing)
		set_caret_column(get_caret_column() - closing.length())
	elif finish != "":
		_step_over(finish, false)
	_select_inserted(String(item.get("select", "")), insert, line, from)
	end_complex_operation()
	_applying = false

	if bool(item.get("chain", false)):
		_queue_request()


func _step_over(character: String, add_if_missing: bool) -> void:
	var text := get_line(get_caret_line())
	var column := get_caret_column()
	if column < text.length() and text.substr(column, 1) == character:
		set_caret_column(column + 1)
	elif add_if_missing:
		insert_text_at_caret(character)


func _select_inserted(wanted: String, inserted: String, line: int, from: int) -> void:
	if wanted.is_empty():
		return
	var at := inserted.find(wanted)
	if at < 0:
		return
	var before := inserted.substr(0, at)
	var rows := before.count("\n")
	var column := before.length() - (before.rfind("\n") + 1)
	if rows == 0:
		column += from
	select(line + rows, column, line + rows, column + wanted.length())


func _on_typed() -> void:
	if not auto_popup or _applying or Engine.get_process_frames() <= _quiet_until_frame:
		return
	var before := _text_before_caret()
	if before.is_empty():
		return
	var last := before.substr(before.length() - 1)
	if Completer.is_word_char(last) or ((last == " " or last == ",") and Completer.opens_after_separator(before)):
		_queue_request()


func _queue_request() -> void:
	if _request_queued:
		return
	_request_queued = true
	_request_now.call_deferred()


func _request_now() -> void:
	_request_queued = false
	if is_inside_tree() and has_focus():
		request_code_completion(true)


func _update_hint() -> void:
	var hint := Completer.hint(_text_before_caret()) if auto_popup else ""
	if hint != _last_hint:
		_last_hint = hint
		set_code_hint(hint)


func _text_before_caret() -> String:
	return get_line(get_caret_line()).substr(0, get_caret_column())


func _kind_of(kind: int) -> CodeEdit.CodeCompletionKind:
	match kind:
		Completer.Kind.SPEAKER:
			return CodeEdit.KIND_CLASS
		Completer.Kind.COMMAND:
			return CodeEdit.KIND_FUNCTION
		Completer.Kind.EFFECT:
			return CodeEdit.KIND_MEMBER
		Completer.Kind.VARIABLE:
			return CodeEdit.KIND_VARIABLE
		Completer.Kind.LABEL:
			return CodeEdit.KIND_CONSTANT
		Completer.Kind.VALUE:
			return CodeEdit.KIND_ENUM
	return CodeEdit.KIND_PLAIN_TEXT


func _icon_of(kind: int) -> Texture2D:
	match kind:
		Completer.Kind.SPEAKER:
			return Style.icon("Skeleton2D")
		Completer.Kind.COMMAND:
			return Style.icon("MemberMethod")
		Completer.Kind.EFFECT:
			return Style.icon("RichTextEffect")
		Completer.Kind.VARIABLE:
			return Style.icon("MemberProperty")
		Completer.Kind.LABEL:
			return Style.icon("MemberConstant")
		Completer.Kind.SNIPPET:
			return Style.icon("TextFile")
	return null


func _speaker_of_line() -> String:
	for l in range(get_caret_line(), -1, -1):
		var m := DialogueParser.match_speaker(get_line(l).strip_edges())
		if m != null:
			return m.get_string(1).strip_edges()
	return ""
