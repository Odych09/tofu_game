@tool
extends VBoxContainer

const ManagerScript := preload("../runtime/dialogue_manager.gd")
const Style := preload("ds_style.gd")
const BASE_SIZE := Vector2i(960, 540)

signal play_requested(start_label: String)
signal log_message(text: String, severity: String)
signal finished(variables: Dictionary)
signal variables_changed(variables: Dictionary)

var compact: bool = false

var _mgr
var _viewport: SubViewport
var _theme_option: OptionButton
var _label_option: OptionButton
var _speaker_option: OptionButton
var _mood_edit: LineEdit
var _line_edit: LineEdit
var _mute: CheckBox
var _auto: CheckBox
var _choice_row: HFlowContainer
var _debounce: Timer

var _theme: DialogueTheme
var _variables: Dictionary = {}
var _speakers: Dictionary = {}
var _last_play: Dictionary = {}
var _preset_count: int = 0


func _ready() -> void:
	_theme = DialogueTheme.create(DialogueTheme.Preset.CARTOON)
	_preset_count = DialogueTheme.Preset.keys().size()
	_build_ui()
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = 0.25
	_debounce.timeout.connect(_refresh)
	add_child(_debounce)
	_ensure_manager()
	_play_sample.call_deferred("line")
	visibility_changed.connect(_on_visibility)
	_on_visibility()


func _exit_tree() -> void:
	if _mgr != null and is_instance_valid(_mgr) and _mgr.is_active:
		_mgr.end_dialogue()


func _on_visibility() -> void:
	var live := is_visible_in_tree()
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
		_viewport.process_mode = Node.PROCESS_MODE_INHERIT if live else Node.PROCESS_MODE_DISABLED
	if _mgr != null and is_instance_valid(_mgr):
		_mgr.process_mode = Node.PROCESS_MODE_ALWAYS if live else Node.PROCESS_MODE_DISABLED


func _build_ui() -> void:
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	add_child(top)
	if not compact:
		top.add_child(Style.label("Theme"))
		_theme_option = OptionButton.new()
		_theme_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_theme_option.tooltip_text = "Preview theme. A DialogueScript resource with its own style overrides this, exactly like in the game."
		for i in _preset_count:
			_theme_option.add_item(DialogueTheme.preset_name(i))
			_theme_option.set_item_metadata(i, i)
		_theme_option.item_selected.connect(_on_theme_selected)
		top.add_child(_theme_option)
	else:
		top.add_child(Style.label("Live preview", 0, Style.dim_text()))
		top.add_child(Style.spacer())
	_auto = CheckBox.new()
	_auto.text = "Auto"
	_auto.tooltip_text = "Lines continue by themselves"
	_auto.toggled.connect(_on_auto_toggled)
	top.add_child(_auto)
	_mute = CheckBox.new()
	_mute.text = "Mute"
	_mute.button_pressed = compact
	_mute.toggled.connect(_on_mute_toggled)
	top.add_child(_mute)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.box(Style.dark1(), 8, Style.pop("blue") * Color(1, 1, 1, 0.7), 2, 4))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(frame)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = float(BASE_SIZE.x) / float(BASE_SIZE.y)
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect.custom_minimum_size = Vector2(260, 146)
	frame.add_child(aspect)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.focus_mode = Control.FOCUS_CLICK
	aspect.add_child(holder)
	_viewport = SubViewport.new()
	_viewport.size = BASE_SIZE
	_viewport.size_2d_override = BASE_SIZE
	_viewport.size_2d_override_stretch = true
	_viewport.disable_3d = true
	_viewport.handle_input_locally = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_viewport)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.42, 0.78, 1.0), Color(1.0, 0.82, 0.68)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_choice_row = HFlowContainer.new()
	if compact:
		var samples := HFlowContainer.new()
		add_child(samples)
		samples.add_child(Style.label("Try:", 0, Style.dim_text()))
		for s in [["Line", "line"], ["Choices", "choice"], ["Long text", "long"], ["Two speakers", "two"], ["Stage + background", "stage"]]:
			var b := Button.new()
			b.text = s[0]
			b.pressed.connect(play_sample.bind(s[1]))
			samples.add_child(b)
		add_child(_choice_row)
		return

	var controls := HFlowContainer.new()
	add_child(controls)
	var play := Style.button("Play", "Play", "Play / restart from the chosen label (F5)")
	play.pressed.connect(func(): play_requested.emit(_selected_label()))
	controls.add_child(play)
	_label_option = OptionButton.new()
	_label_option.tooltip_text = "Start from this label"
	controls.add_child(_label_option)
	controls.add_child(_button("Next", "", advance))
	controls.add_child(_button("Skip typing", "", skip_typing))
	controls.add_child(_button("Stop", "Stop", stop))
	set_labels([])
	add_child(_choice_row)

	var quick := HBoxContainer.new()
	add_child(quick)
	_speaker_option = OptionButton.new()
	_speaker_option.tooltip_text = "Test speaker"
	quick.add_child(_speaker_option)
	_mood_edit = LineEdit.new()
	_mood_edit.placeholder_text = "mood"
	_mood_edit.custom_minimum_size.x = 70
	quick.add_child(_mood_edit)
	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "Quick test line ([wave]tags[/wave] and {wait 0.3} work)"
	_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line_edit.text_submitted.connect(func(_t: String): _say_quick())
	quick.add_child(_line_edit)
	quick.add_child(_button("Say", "", _say_quick))
	refresh_speakers(_speakers)


func _button(text: String, icon_name: String, callback: Callable) -> Button:
	var b := Style.button(text, icon_name)
	b.pressed.connect(callback)
	return b


func _ensure_manager() -> void:
	if _mgr != null and is_instance_valid(_mgr):
		return
	_mgr = ManagerScript.new()
	_mgr.editor_preview = true
	_mgr.pause_game = false
	_mgr.audio_muted = _mute.button_pressed
	_mgr.auto_advance = _auto.button_pressed
	_viewport.add_child(_mgr)
	_on_visibility()
	_mgr.set_style(_theme)
	for s in _speakers.values():
		_mgr.register_speaker(s)
	_mgr.dialogue_finished.connect(_on_finished)
	_mgr.line_started.connect(_on_line_started)
	_mgr.line_finished.connect(func(_l: Dictionary): _clear_choice_buttons())
	_mgr.choice_made.connect(func(i: int, o: Dictionary):
		log_message.emit("Choice #%d picked: \"%s\"  => %s" % [i + 1, o.get("text", ""), o.get("goto", "(continue)")], "info"))
	_mgr.command.connect(func(cmd: String, args: Array):
		log_message.emit("command(\"%s\", %s)  - emitted; your game decides what it does" % [cmd, str(args)], "info"))


func _on_auto_toggled(on: bool) -> void:
	if _mgr != null and is_instance_valid(_mgr):
		_mgr.auto_advance = on


func _on_mute_toggled(on: bool) -> void:
	if _mgr != null and is_instance_valid(_mgr):
		_mgr.audio_muted = on


func _apply_style() -> void:
	_ensure_manager()
	if _mgr.style != _theme or _mgr.get_box() == null:
		_mgr.set_style(_theme)


func _on_line_started(line: Dictionary) -> void:
	variables_changed.emit((_mgr.variables as Dictionary).duplicate(true))
	if not compact:
		var who := String(line.get("speaker", ""))
		log_message.emit("%s%s" % [(who + ": ") if who != "" else "", String(line.get("text", "")).replace("\n", " / ")], "line")
	_clear_choice_buttons()
	if not compact and String(line.get("type", "say")) == "choice":
		var opts: Array = line.get("options", [])
		for i in opts.size():
			var b := Button.new()
			b.text = "%d. %s" % [i + 1, String((opts[i] as Dictionary).get("text", ""))]
			b.pressed.connect(choose.bind(i))
			_choice_row.add_child(b)


func _clear_choice_buttons() -> void:
	for c in _choice_row.get_children():
		c.queue_free()


func _on_finished() -> void:
	_clear_choice_buttons()
	if not compact:
		log_message.emit("Dialogue finished.", "info")
	finished.emit((_mgr.variables as Dictionary).duplicate(true))


func play(source: Variant, start_label: String = "") -> void:
	_last_play = {"source": source, "label": start_label}
	_play_last()


func play_script_text(res: DialogueScript, text: String, start_label: String = "") -> void:
	var tmp := DialogueScript.new()
	tmp.text = text
	tmp.speakers = res.speakers
	tmp.style = res.style
	play(tmp, start_label)


func _play_last() -> void:
	if _last_play.is_empty():
		return
	_ensure_manager()
	stop()
	_apply_style()
	_mgr.variables = _variables.duplicate(true)
	if not _mgr.start(_last_play["source"], String(_last_play["label"])):
		log_message.emit("Nothing to play: the script is empty or the preview is busy.", "warning")


func stop() -> void:
	if _mgr != null and is_instance_valid(_mgr) and _mgr.is_active:
		_mgr.end_dialogue()
	_clear_choice_buttons()


func advance() -> void:
	if _mgr != null and _mgr.is_active:
		_mgr.advance_line()


func skip_typing() -> void:
	if _mgr != null and _mgr.is_active and _mgr.get_box() != null:
		_mgr.get_box().skip_typing()


func choose(index: int) -> void:
	if _mgr != null and _mgr.is_active and _mgr.get_box() != null:
		_mgr.get_box().choose(index)


func set_variables(vars: Dictionary) -> void:
	_variables = vars


func set_labels(labels: Array) -> void:
	if _label_option == null:
		return
	var keep := _selected_label()
	_label_option.clear()
	_label_option.add_item("(beginning)")
	_label_option.set_item_metadata(0, "")
	for l in labels:
		_label_option.add_item("~ " + String(l))
		_label_option.set_item_metadata(_label_option.item_count - 1, String(l))
		if String(l) == keep:
			_label_option.select(_label_option.item_count - 1)


func get_start_label() -> String:
	return _selected_label()


func _selected_label() -> String:
	if _label_option == null or _label_option.selected < 0:
		return ""
	return String(_label_option.get_item_metadata(_label_option.selected))


func refresh_speakers(speakers: Dictionary) -> void:
	_speakers = speakers
	if _mgr != null and is_instance_valid(_mgr):
		for s in speakers.values():
			_mgr.register_speaker(s)
	if _speaker_option == null:
		return
	var keep := _speaker_option.get_item_text(_speaker_option.selected) if _speaker_option.selected >= 0 else ""
	_speaker_option.clear()
	_speaker_option.add_item("(narrator)")
	_speaker_option.set_item_metadata(0, "")
	for key in speakers:
		var s: DialogueSpeaker = speakers[key]
		_speaker_option.add_item(s.display_name)
		_speaker_option.set_item_metadata(_speaker_option.item_count - 1, s.display_name)
		if s.display_name == keep:
			_speaker_option.select(_speaker_option.item_count - 1)


func refresh_project_themes(paths: Array) -> void:
	if _theme_option == null:
		return
	var keep_path := ""
	if _theme_option.selected >= _preset_count:
		keep_path = String(_theme_option.get_item_metadata(_theme_option.selected))
	while _theme_option.item_count > _preset_count:
		_theme_option.remove_item(_theme_option.item_count - 1)
	var bundled := DialogueSettings.addon_dir()
	for p in paths:
		if String(p).begins_with(bundled):
			continue
		_theme_option.add_item("res: " + String(p).get_file())
		_theme_option.set_item_metadata(_theme_option.item_count - 1, String(p))
		if String(p) == keep_path:
			_theme_option.select(_theme_option.item_count - 1)


func use_theme(theme: DialogueTheme, path: String = "") -> void:
	_theme = theme
	if _theme_option != null:
		for i in _theme_option.item_count:
			if i >= _preset_count and String(_theme_option.get_item_metadata(i)) == path:
				_theme_option.select(i)
	_refresh()


func touch() -> void:
	_debounce.start()


func _on_theme_selected(index: int) -> void:
	if index < _preset_count:
		_theme = DialogueTheme.create(index as DialogueTheme.Preset)
	else:
		var res := load(String(_theme_option.get_item_metadata(index)))
		if res is DialogueTheme:
			_theme = res
		else:
			log_message.emit("Not a DialogueTheme: %s" % _theme_option.get_item_text(index), "warning")
			return
	_refresh()


func _refresh() -> void:
	_ensure_manager()
	var was_active: bool = _mgr.is_active
	if was_active:
		_mgr.end_dialogue()
	_mgr.set_style(_theme)
	if was_active and not _last_play.is_empty():
		_play_last()
	else:
		_play_sample("line")
	if compact:
		skip_typing()


func _sample_name(i: int) -> String:
	var names: Array[String] = []
	for key in _speakers:
		var s: DialogueSpeaker = _speakers[key]
		if s.has_portrait():
			names.append(s.display_name)
	for key in _speakers:
		var s: DialogueSpeaker = _speakers[key]
		if not names.has(s.display_name):
			names.append(s.display_name)
	var fallback := ["Fenn", "Mr Dialogue"]
	return names[i] if i < names.size() else fallback[i]


func play_sample(kind: String) -> void:
	_play_sample(kind)
	if compact:
		skip_typing()


func _play_sample(kind: String) -> void:
	_ensure_manager()
	if _mgr.is_active:
		if kind == "line":
			return
		_mgr.end_dialogue()
	var a := _sample_name(0)
	var b := _sample_name(1)
	var nodes: Array = []
	match kind:
		"choice":
			nodes = [{"type": "choice", "speaker": a, "text": "Which one will you pick?", "options": [
				{"text": "The first option", "goto": ""}, {"text": "The second one", "goto": ""}, {"text": "Something else", "goto": ""}]}]
		"long":
			nodes = [{"type": "say", "speaker": a, "mood": "happy",
				"text": "This is a much longer line, so you can check how the text wraps, how much room it has and whether the box is tall enough. [wave]Dialogue[/wave] should always be easy to read, even when somebody writes a whole paragraph."}]
		"two":
			nodes = [{"type": "say", "speaker": a, "text": "Hi there! I'm %s." % a},
				{"type": "say", "speaker": b, "mood": "sad", "side": "right", "text": "And I'm %s. Nice to meet you." % b},
				{"type": "say", "speaker": b, "text": "Both lines can use named speakers."}]
		"stage":
			nodes = []
			var bg_path := DialogueSettings.addon_dir().path_join("examples/backgrounds/dream_sky.png")
			if ResourceLoader.exists(bg_path):
				nodes.append({"type": "bg", "path": bg_path, "time": 0.0})
			nodes.append({"type": "show", "name": a, "pos": "left", "mood": ""})
			nodes.append({"type": "show", "name": b, "pos": "right", "mood": ""})
			nodes.append({"type": "say", "speaker": a, "mood": "happy", "text": "Characters can stand on a stage, like in a visual novel."})
			nodes.append({"type": "say", "speaker": b, "text": "The one who isn't talking gets a little darker."})
		_:
			nodes = [{"type": "say", "speaker": a, "mood": "happy",
				"text": "Hello! This is a [wave]live[/wave] [bounce]preview[/bounce] of this theme."}]
	_last_play = {"source": nodes, "label": ""}
	_play_last()


func _say_quick() -> void:
	if _line_edit == null:
		return
	var text := _line_edit.text.strip_edges()
	if text == "":
		return
	var line := {"type": "say", "speaker": String(_speaker_option.get_item_metadata(maxi(_speaker_option.selected, 0))), "text": text}
	if _mood_edit.text.strip_edges() != "":
		line["mood"] = _mood_edit.text.strip_edges()
	play([line], "")
