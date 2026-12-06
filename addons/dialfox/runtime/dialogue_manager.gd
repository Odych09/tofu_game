#in the start i knew how it works, now only god does >:3
@tool
extends Node

signal dialogue_started
signal dialogue_finished
signal line_started(line: Dictionary)
signal line_finished(line: Dictionary)
signal choice_made(index: int, option: Dictionary)
signal command(cmd: String, args: Array)
signal variable_changed(variable_name: String, value: Variant)
signal _step_done(choice: int)

var is_active: bool = false
var current_dialogue: Array = []
var current_line_index: int = 0
var variables: Dictionary = {}
var speakers: Dictionary = {}
var history: Array = []
var history_limit: int = 200

var accept_actions: Array[String] = ["ui_accept"]:
	set(value):
		accept_actions = value
		if _box: _box.accept_actions = value
var skip_action: String = "ui_cancel":
	set(value):
		skip_action = value
		if _box: _box.skip_action = value
var allow_skip_typing: bool = true:
	set(value):
		allow_skip_typing = value
		if _box: _box.allow_skip_typing = value
var auto_advance: bool = false:
	set(value):
		auto_advance = value
		if _box: _box.auto_advance = value
var auto_delay: float = 1.2:
	set(value):
		auto_delay = value
		if _box: _box.auto_delay = value
var voice_folder: String = DialogueSettings.get_value(DialogueSettings.KEY_VOICE_FOLDER)
var sfx_folder: String = DialogueSettings.get_value(DialogueSettings.KEY_SFX_FOLDER)
var music_folder: String = DialogueSettings.get_value(DialogueSettings.KEY_MUSIC_FOLDER)
var background_folder: String = DialogueSettings.get_value(DialogueSettings.KEY_BACKGROUND_FOLDER)
var sfx_library: Dictionary = {}
var speaker_folders: Array[String] = DialogueSettings.get_speaker_folders()
var pause_game: bool = false
var audio_bus: StringName = &"SFX":
	set(value):
		audio_bus = value
		if _voice: _voice.bus = value if AudioServer.get_bus_index(value) != -1 else &"Master"
var style: DialogueTheme
var themes: Dictionary = {}
var commands: Dictionary = {}
var editor_preview: bool = false
var audio_muted: bool = false:
	set(value):
		audio_muted = value
		if _voice: _voice.muted = value

var _canvas: CanvasLayer
var _box: DialogueBox
var _voice: DialogueVoice
var _labels: Dictionary = {}
var _session: int = 0
var _was_paused: bool = false
var _default_style: DialogueTheme
var _targets: Dictionary = {}


func _ready() -> void:
	if Engine.is_editor_hint() and not editor_preview:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_voice = DialogueVoice.new()
	add_child(_voice)
	_voice.bus = audio_bus if AudioServer.get_bus_index(audio_bus) != -1 else &"Master"
	_voice.muted = audio_muted

	_canvas = CanvasLayer.new()
	_canvas.layer = 100
	add_child(_canvas)

	register_themes_in_folders()
	_default_style = _pick_default_theme()
	style = _default_style
	_make_box(style)

	for folder in speaker_folders:
		register_speakers_in_folder(folder)
	if not editor_preview:
		_load_default_variables()


func _pick_default_theme() -> DialogueTheme:
	var path := String(DialogueSettings.get_value(DialogueSettings.KEY_DEFAULT_THEME))
	if path != "" and ResourceLoader.exists(path):
		var res := load(path)
		if res is DialogueTheme:
			return res
	return DialogueTheme.create(DialogueTheme.Preset.CARTOON)


func _make_box(s: DialogueTheme) -> void:
	var state := {}
	if _box:
		state = _box.get_scene_state()
		_canvas.remove_child(_box)
		_box.queue_free()
	_box = DialogueBox.new()
	_box.accept_actions = accept_actions
	_box.skip_action = skip_action
	_box.allow_skip_typing = allow_skip_typing
	_box.auto_advance = auto_advance
	_box.auto_delay = auto_delay
	_box.target_provider = _target_position
	_canvas.add_child(_box)
	_box.setup(s, _voice)
	_box.step_done.connect(func(choice: int): _step_done.emit(choice))
	_box.command.connect(_on_box_command)
	if is_active:
		_box.restore_scene_state(state)


func set_style(s: DialogueTheme) -> void:
	style = s if s else _default_style
	if _canvas:
		_make_box(style)


func register_theme(theme_name: String, t: DialogueTheme) -> void:
	if t:
		themes[theme_name.strip_edges().to_lower()] = t


func register_themes_in_folders() -> void:
	for folder in DialogueSettings.get_theme_folders():
		register_themes_in_folder(folder)


func register_themes_in_folder(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		var file := f.trim_suffix(".remap")
		if file.ends_with(".tres") or file.ends_with(".res"):
			var res := load(path.path_join(file))
			if res is DialogueTheme:
				register_theme(file.get_basename(), res)


func set_style_by_name(theme_name: String) -> bool:
	var key := theme_name.strip_edges().to_lower().replace(" ", "_")
	if themes.has(key):
		set_style(themes[key])
		return true
	var presets := DialogueTheme.Preset.keys()
	for i in presets.size():
		if String(presets[i]).to_lower() == key:
			set_style(DialogueTheme.create(i as DialogueTheme.Preset))
			return true
	push_warning("DialFox: no theme called '%s'" % theme_name)
	return false


func register_speaker(s: DialogueSpeaker) -> void:
	if s == null:
		return

	# Keep the resource's explicit ID as its primary key, and also allow
	# dialogue lines to refer to it by the visible display name.
	var key := s.get_key()
	if key != "":
		speakers[key] = s

	var display_key := s.display_name.strip_edges().to_lower()
	if display_key != "":
		speakers[display_key] = s


func register_speakers_in_folder(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		var file := f.trim_suffix(".remap")
		if file.ends_with(".tres") or file.ends_with(".res"):
			var res := load(path.path_join(file))
			if res is DialogueSpeaker:
				register_speaker(res)


func get_speaker(speaker_name: String) -> DialogueSpeaker:
	var key := speaker_name.strip_edges().to_lower()
	if key == "":
		return null
	if not speakers.has(key):
		speakers[key] = DialogueSpeaker.make_adhoc(speaker_name.strip_edges())
	return speakers[key]


func register_target(speaker_name: String, node: Node) -> void:
	_targets[speaker_name.strip_edges().to_lower()] = node


func _target_position(key: String) -> Variant:
	var n: Node = _targets.get(key, null)
	if n == null or not is_instance_valid(n):
		return null
	if n is CanvasItem:
		return (n as CanvasItem).get_global_transform_with_canvas().origin
	if n is Node3D:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			return cam.unproject_position((n as Node3D).global_position)
	return null


func register_command(command_name: String, handler: Callable) -> void:
	commands[command_name.strip_edges().to_lower()] = handler


func unregister_command(command_name: String) -> void:
	commands.erase(command_name.strip_edges().to_lower())


func start(source: Variant, start_label: String = "") -> bool:
	if is_active or _box == null:
		return false
	var nodes := _load_nodes(source)
	if nodes.is_empty():
		push_warning("DialFox: nothing to say (empty dialogue).")
		return false

	current_dialogue = nodes
	_labels = {}
	for i in nodes.size():
		if String(nodes[i].get("type", "")) == "label":
			_labels[String(nodes[i]["name"])] = i

	if source is DialogueScript and source.style:
		set_style_if_different(source.style)
	elif style != _box.style:
		_make_box(style)

	is_active = true
	history.clear()
	_session += 1
	if pause_game:
		_was_paused = get_tree().paused
		get_tree().paused = true
	dialogue_started.emit()
	_run(_labels.get(start_label, 0), _session)
	return true


func set_style_if_different(s: DialogueTheme) -> void:
	if _box.style != s:
		_make_box(s)


func say(speaker_name: String, text: String, extra: Dictionary = {}) -> bool:
	var line := {"type": "say", "speaker": speaker_name, "text": text}
	line.merge(extra, true)
	return start([line])


func start_dialogue(lines: Array) -> void:
	start(lines)


func advance_line() -> void:
	if is_active and _box:
		_box.request_accept()


func end_dialogue() -> void:
	if not is_active:
		return
	is_active = false
	_session += 1
	_step_done.emit(-1)
	_box.close()
	_voice.stop_clip()
	_voice.stop_music(0.6)
	current_dialogue = []
	current_line_index = 0
	if pause_game:
		get_tree().paused = _was_paused
	dialogue_finished.emit()


func get_box() -> DialogueBox:
	return _box


func get_current_line() -> Dictionary:
	if current_line_index < current_dialogue.size():
		return current_dialogue[current_line_index]
	return {}


func _load_nodes(source: Variant) -> Array:
	if source is DialogueScript:
		for s in source.speakers:
			register_speaker(s)
		return DialogueParser.parse(source.text)
	if source is String or source is StringName:
		var text := String(source)
		if (text.begins_with("res://") or text.begins_with("user://")) and FileAccess.file_exists(text):
			text = FileAccess.get_file_as_string(text)
		return DialogueParser.parse(text)
	if source is Dictionary:
		return _normalize([source])
	if source is Array:
		return _normalize(source)
	return []


func _normalize(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		if l is String:
			out.append({"type": "say", "speaker": "", "text": l})
		elif l is Dictionary:
			var d: Dictionary = l.duplicate()
			if not d.has("type"):
				d["type"] = "choice" if d.has("options") else "say"
			out.append(d)
	return out


func _run(start_index: int, session: int) -> void:
	var i := start_index
	while i < current_dialogue.size():
		var n: Dictionary = current_dialogue[i]
		current_line_index = i
		var jump_to := -1
		match String(n.get("type", "say")):
			"say":
				await _present(n, [])
				if session != _session:
					return
			"choice":
				var opts := _visible_options(n)
				if not opts.is_empty():
					var picked: int = await _present(n, opts)
					if session != _session:
						return
					if picked >= 0 and picked < opts.size():
						choice_made.emit(picked, opts[picked])
						jump_to = _label_index(String(opts[picked].get("goto", "")))
			"jump":
				jump_to = _label_index(String(n.get("to", "")))
			"set":
				_do_set(n)
			"calc":
				_set_variable(String(n.get("var", "")), _eval_expr(String(n.get("expr", ""))))
			"if":
				if _eval(n):
					jump_to = _label_index(String(n.get("goto", "")))
			"random":
				var targets: Array = n.get("targets", [])
				if not targets.is_empty():
					jump_to = _label_index(String(targets.pick_random()))
			"event":
				await _run_event(String(n.get("name", "")), n.get("args", []))
				if session != _session:
					return
			"wait":
				await get_tree().create_timer(float(n.get("time", 0.0))).timeout
				if session != _session:
					return
			"show":
				_box.stage_show(get_speaker(String(n.get("name", ""))), String(n.get("pos", "")), String(n.get("mood", "")))
			"hide":
				_box.stage_hide(String(n.get("name", "")))
			"bg":
				_box.set_background(_find_background(String(n.get("path", "none"))), float(n.get("time", 0.5)))
			"fade":
				var t := float(n.get("time", 0.6))
				_box.fade(bool(n.get("to", true)), _color_from(String(n.get("color", "black"))), t)
				await get_tree().create_timer(t).timeout
				if session != _session:
					return
			"music":
				_do_music(String(n.get("name", "")))
			"play_sfx":
				_play_named_sfx(String(n.get("name", "")))
			"shake":
				_box.shake(float(n.get("amp", 8.0)), float(n.get("time", 0.4)))
				command.emit("shake", [n.get("amp", 8.0)])
			"flash":
				_box.flash()
				command.emit("flash", [])
			"theme":
				set_style_by_name(String(n.get("name", "")))
			"clear":
				_box.clear_page()
			"end":
				break
		if jump_to == -2:
			break
		i = jump_to if jump_to >= 0 else i + 1
	if session == _session:
		end_dialogue()


func _label_index(label_name: String) -> int:
	if label_name == "":
		return -1
	if label_name.to_lower() == "end":
		return -2
	if _labels.has(label_name):
		return _labels[label_name]
	push_warning("DialFox: no label called '%s'" % label_name)
	return -1


func _visible_options(n: Dictionary) -> Array:
	var out: Array = []
	for o in n.get("options", []):
		var od: Dictionary = o
		var cond := String(od.get("cond", ""))
		if cond != "" and not _truthy(_eval_expr(cond)):
			continue
		var oc: Dictionary = od.duplicate()
		oc["text"] = _interpolate(String(oc.get("text", "")))
		out.append(oc)
	return out


func _present(n: Dictionary, opts: Array) -> int:
	var line := n.duplicate()
	line["text"] = _interpolate(String(line.get("text", "")))
	if String(n.get("type", "say")) == "choice":
		line["options"] = opts
	var spk := get_speaker(String(line.get("speaker", "")))
	var clip := _resolve_clip(line, spk)
	history.append({"speaker": String(line.get("speaker", "")), "text": String(line["text"])})
	if history.size() > history_limit:
		history.pop_front()
	_box.show_line(line, spk, clip)
	line_started.emit(line)
	var result: int = await _step_done
	line_finished.emit(line)
	return result


func _run_event(event_name: String, args: Array) -> void:
	var key := event_name.strip_edges().to_lower()
	command.emit("event", [event_name] + args)
	if commands.has(key):
		var h: Callable = commands[key]
		if h.is_valid():
			await h.call(args)


func _set_variable(key: String, value: Variant) -> void:
	if key == "":
		return
	variables[key] = value
	variable_changed.emit(key, value)


func _interpolate(text: String) -> String:
	if not (text.contains("{$") or text.contains("{=")):
		return text
	for k in variables:
		text = text.replace("{$%s}" % str(k), str(variables[k]))
	var re := RegEx.new()
	re.compile("\\{=([^}]*)\\}")
	for m in re.search_all(text):
		text = text.replace(m.get_string(0), str(_eval_expr(m.get_string(1))))
	return text


func _do_set(n: Dictionary) -> void:
	var key := String(n.get("var", ""))
	var value: Variant = n.get("value")
	var cur: Variant = variables.get(key, 0 if (value is int or value is float) else "")
	var result: Variant = value
	var numeric := (cur is int or cur is float) and (value is int or value is float)
	match String(n.get("op", "=")):
		"+=":
			result = cur + value if (numeric or (cur is String and value is String)) else str(cur) + str(value)
		"-=":
			result = cur - value if numeric else cur
		"*=":
			result = cur * value if numeric else cur
		"/=":
			result = cur / value if (numeric and value != 0) else cur
	_set_variable(key, result)

const _EXPR_RESERVED: Array[String] = ["and", "or", "not", "in", "true", "false", "null", "if", "else", "self", "as", "is", "PI", "TAU", "INF", "NAN"]
static var _identifier_re: RegEx


func _eval_expr(expr: String) -> Variant:
	var names := PackedStringArray()
	var values: Array = []
	for k in variables:
		var key := String(k)
		if key.is_valid_identifier():
			names.append(key)
			values.append(variables[k])
	if _identifier_re == null:
		_identifier_re = RegEx.new()
		_identifier_re.compile("\\b([A-Za-z_][A-Za-z0-9_]*)\\b(?!\\s*\\()")
	for m in _identifier_re.search_all(expr):
		var ident: String = m.get_string(1)
		if not names.has(ident) and not _EXPR_RESERVED.has(ident):
			names.append(ident)
			values.append(0)
	var e := Expression.new()
	if e.parse(expr, names) != OK:
		push_warning("DialFox: cannot read expression '%s' (%s)" % [expr, e.get_error_text()])
		return null
	var r: Variant = e.execute(values, null, false)
	if e.has_execute_failed():
		push_warning("DialFox: expression '%s' failed: %s" % [expr, e.get_error_text()])
		return null
	return r


func _truthy(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String:
		return v != ""
	return true


func _eval(n: Dictionary) -> bool:
	if String(n.get("op", "")) == "expr":
		return _truthy(_eval_expr(String(n.get("expr", ""))))
	var a: Variant = variables.get(String(n.get("var", "")), null)
	var b: Variant = n.get("value")
	if a == null:
		a = 0 if (b is int or b is float) else ("" if b is String else false)
	var op := String(n.get("op", ""))
	if op == "truthy":
		return _truthy(a)
	var num := (a is int or a is float) and (b is int or b is float)
	if not num and (a is String or b is String):
		a = str(a)
		b = str(b)
	elif not num and typeof(a) != typeof(b):
		return op == "!="
	match op:
		"==": return a == b
		"!=": return a != b
		">": return a > b
		"<": return a < b
		">=": return a >= b
		"<=": return a <= b
	return false


func get_state() -> Dictionary:
	return {"variables": variables.duplicate(true)}


func set_state(state: Dictionary) -> void:
	variables = (state.get("variables", {}) as Dictionary).duplicate(true)


func save_state(path: String = "user://dialogue_state.json") -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var plain := {}
	for k in variables:
		var v: Variant = variables[k]
		plain[str(k)] = v if (v is bool or v is int or v is float or v is String) else str(v)
	f.store_string(JSON.stringify(plain, "\t"))
	return OK


func load_state(path: String = "user://dialogue_state.json") -> bool:
	return _load_variables_file(path, true)


func _load_default_variables() -> void:
	var path := String(DialogueSettings.get_value(DialogueSettings.KEY_VARIABLES_FILE))
	if path != "":
		_load_variables_file(path, false)


func _load_variables_file(path: String, overwrite: bool) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	for k in data:
		var v: Variant = data[k]
		if v is float and is_equal_approx(v, roundf(v)) and not str(v).contains("."):
			v = int(v)
		if overwrite or not variables.has(k):
			variables[k] = v
	return true


func _resolve_clip(line: Dictionary, _spk: DialogueSpeaker) -> AudioStream:
	var direct: Variant = line.get("audio", null)
	if direct is AudioStream:
		return direct
	var clip_name := String(line.get("clip", ""))
	if clip_name != "":
		return _find_audio(voice_folder, clip_name)
	return null


func _find_audio(folder: String, file_name: String) -> AudioStream:
	for ext in ["", ".ogg", ".wav", ".mp3"]:
		var path = (file_name + ext) if file_name.begins_with("res://") else folder.path_join(file_name + ext)
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res
	push_warning("DialFox: audio '%s' not found in %s" % [file_name, folder])
	return null


func _find_background(name_or_path: String) -> Texture2D:
	if name_or_path == "" or name_or_path.to_lower() == "none":
		return null
	for ext in ["", ".png", ".jpg", ".jpeg", ".webp"]:
		var path = name_or_path + ext if name_or_path.begins_with("res://") else background_folder.path_join(name_or_path + ext)
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is Texture2D:
				return res
	push_warning("DialFox: background '%s' not found in %s" % [name_or_path, background_folder])
	return null


func _color_from(s: String) -> Color:
	return Color.from_string(s, Color.BLACK)


func _do_music(music_name: String) -> void:
	if music_name.to_lower() == "stop" or music_name == "":
		_voice.stop_music()
		return
	var stream: AudioStream = sfx_library.get(music_name, null)
	if stream == null:
		stream = _find_audio(music_folder, music_name)
	if stream != null:
		_voice.play_music(stream)


func _play_named_sfx(sfx_name: String) -> void:
	var stream: AudioStream = sfx_library.get(sfx_name, null)
	if stream == null:
		stream = _find_audio(sfx_folder, sfx_name)
	_voice.play_sfx(stream)


func _on_box_command(cmd: String, args: Array) -> void:
	if cmd == "sfx" and args.size() > 0:
		_play_named_sfx(String(args[0]))
		return
	if cmd == "event" and args.size() > 0:
		var key := String(args[0]).to_lower()
		if commands.has(key):
			var h: Callable = commands[key]
			if h.is_valid():
				h.call(args.slice(1))
	command.emit(cmd, args)
