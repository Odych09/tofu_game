@tool
extends ScrollContainer

const Style := preload("ds_style.gd")

signal log_message(text: String, severity: String)

var _edits: Dictionary = {}
var _status_box: VBoxContainer
var _vars_edit: TextEdit
var _dialog: EditorFileDialog
var _dialog_target: LineEdit


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 760
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	col.add_child(Style.vspace(12))
	col.add_child(Style.label("Settings", 18, Color(0, 0, 0, 0), true))
	_status_box = VBoxContainer.new()
	col.add_child(_status_box)
	_refresh_status()
	col.add_child(Style.note("These are normal Project Settings under  dialfox/. The game reads them too."))

	col.add_child(_heading("Folders"))
	col.add_child(_path_row("New dialogue folder", DialogueSettings.KEY_NEW_FILE_FOLDER, "dir", "Where 'New dialogue' starts saving."))
	col.add_child(_path_row("Voice clips", DialogueSettings.KEY_VOICE_FOLDER, "dir", "(voice=name) looks for name.ogg / .wav / .mp3 here."))
	col.add_child(_path_row("Sound effects", DialogueSettings.KEY_SFX_FOLDER, "dir", "{sfx name} and @sfx name."))
	col.add_child(_path_row("Music", DialogueSettings.KEY_MUSIC_FOLDER, "dir", "@music name."))
	col.add_child(_path_row("Backgrounds", DialogueSettings.KEY_BACKGROUND_FOLDER, "dir", "@bg name."))
	col.add_child(_lines_row("Character folders", DialogueSettings.KEY_SPEAKER_FOLDERS, "One folder per line. DialogueSpeaker files in here are registered automatically."))
	col.add_child(_lines_row("Theme folders", DialogueSettings.KEY_THEME_FOLDERS, "One folder per line. Themes in here can be used with '@theme name'. The addon's own themes are always available."))

	col.add_child(_heading("Look"))
	col.add_child(_path_row("Default theme", DialogueSettings.KEY_DEFAULT_THEME, "file", "The theme used when a dialogue does not say otherwise. Empty = Cartoon."))

	col.add_child(_heading("Starting variables"))
	col.add_child(_path_row("Variables file", DialogueSettings.KEY_VARIABLES_FILE, "file", "A JSON file loaded when the game starts. Edit it below."))
	col.add_child(Style.note("One per line:  name = value   (numbers, true / false or text). These are the values your dialogues start with; the game can overwrite them any time."))
	_vars_edit = TextEdit.new()
	_vars_edit.custom_minimum_size.y = 140
	_vars_edit.placeholder_text = "player_name = Fenn\ngold = 10\nexamples_seen = 0"
	col.add_child(_vars_edit)

	var row := HBoxContainer.new()
	col.add_child(row)
	var save := Style.button("Save settings", "Save")
	save.pressed.connect(_save)
	row.add_child(save)
	var reload := Style.button("Revert", "Reload")
	reload.pressed.connect(_load)
	row.add_child(reload)
	col.add_child(Style.vspace(30))

	_dialog = EditorFileDialog.new()
	_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_dialog.dir_selected.connect(_on_dialog_path)
	_dialog.file_selected.connect(_on_dialog_path)
	add_child(_dialog)
	_load()


const AUTOLOAD_KEY := "autoload/DialFox"


func _manager_path() -> String:
	return DialogueSettings.addon_dir().path_join("runtime/dialogue_manager.gd")


func _refresh_status() -> void:
	for c in _status_box.get_children():
		_status_box.remove_child(c)
		c.queue_free()
	var cfg := ConfigFile.new()
	var version := "?"
	if cfg.load(DialogueSettings.addon_dir().path_join("plugin.cfg")) == OK:
		version = String(cfg.get_value("plugin", "version", "?"))
	var panel: PanelContainer = Style.panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var current: String = String(ProjectSettings.get_setting(AUTOLOAD_KEY, "")).trim_prefix("*")
	var ok: bool = current == _manager_path()
	var fox: TextureRect = Style.mascot("happy" if ok else "oops", 64)
	if fox != null:
		row.add_child(fox)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(Style.heading("DialFox %s" % version))
	if ok:
		text.add_child(Style.note("The DialFox Autoload is set up and points to this addon."))
	elif current == "":
		text.add_child(Style.note("There is no DialFox Autoload, so DialFox.start() will not work in your game."))
		var add := Style.button("Add the Autoload", "Add")
		add.pressed.connect(_set_autoload)
		text.add_child(add)
	else:
		text.add_child(Style.note("An Autoload called DialFox already exists and points to %s. It was left untouched. Point it to this addon only if you want to use this addon's runtime." % current))
		var fix := Style.button("Point it to this addon", "Reload")
		fix.pressed.connect(_set_autoload)
		text.add_child(fix)
	_status_box.add_child(panel)


func _set_autoload() -> void:
	ProjectSettings.set_setting(AUTOLOAD_KEY, "*" + _manager_path())
	var err: Error = ProjectSettings.save()
	if err != OK:
		log_message.emit("Could not save project settings (error %d)." % err, "error")
	else:
		log_message.emit("DialFox Autoload now points to %s" % _manager_path(), "info")
		log_message.emit("Restart the editor if the Autoload list does not update.", "info")
	_refresh_status()


func _on_dialog_path(p: String) -> void:
	if _dialog_target != null:
		_dialog_target.text = p


func _heading(text: String) -> Control:
	var v := VBoxContainer.new()
	v.add_child(Style.vspace(10))
	v.add_child(Style.heading(text))
	v.add_child(HSeparator.new())
	return v


func _path_row(label_text: String, key: String, kind: String, tip: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = 170
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	var e := LineEdit.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.tooltip_text = tip
	row.add_child(e)
	var browse := Style.button("", "Folder" if kind == "dir" else "File")
	browse.pressed.connect(func():
		_dialog_target = e
		_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR if kind == "dir" else EditorFileDialog.FILE_MODE_OPEN_FILE
		_dialog.popup_centered_ratio(0.6))
	row.add_child(browse)
	_edits[key] = e
	return row


func _lines_row(label_text: String, key: String, tip: String) -> Control:
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	v.add_child(l)
	v.add_child(Style.note(tip))
	var t := TextEdit.new()
	t.custom_minimum_size.y = 64
	v.add_child(t)
	_edits[key] = t
	return v


func _load() -> void:
	for key in _edits:
		var ctl: Control = _edits[key]
		var value: Variant = DialogueSettings.get_value(key)
		if ctl is LineEdit:
			(ctl as LineEdit).text = String(value)
		else:
			var lines := PackedStringArray()
			for f in value:
				lines.append(String(f))
			(ctl as TextEdit).text = "\n".join(lines)
	var path := String(DialogueSettings.get_value(DialogueSettings.KEY_VARIABLES_FILE))
	var out := PackedStringArray()
	if path != "" and FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			for k in data:
				var v: Variant = data[k]
				if v is float and is_equal_approx(v, roundf(v)):
					v = int(v)
				out.append("%s = %s" % [k, str(v)])
	_vars_edit.text = "\n".join(out)


func _save() -> void:
	for key in _edits:
		var ctl: Control = _edits[key]
		if ctl is LineEdit:
			ProjectSettings.set_setting(key, (ctl as LineEdit).text.strip_edges())
		else:
			var arr := PackedStringArray()
			for line in (ctl as TextEdit).text.split("\n"):
				if line.strip_edges() != "":
					arr.append(line.strip_edges())
			ProjectSettings.set_setting(key, arr)
	var err := ProjectSettings.save()
	if err != OK:
		log_message.emit("Could not save project settings (error %d)." % err, "error")
		return
	var path := String(DialogueSettings.get_value(DialogueSettings.KEY_VARIABLES_FILE))
	var vars := {}
	for raw in _vars_edit.text.split("\n"):
		var line := String(raw).strip_edges()
		if line == "" or line.begins_with("#") or not line.contains("="):
			continue
		vars[line.get_slice("=", 0).strip_edges()] = DialogueParser.to_value(line.substr(line.find("=") + 1).strip_edges())
	if path != "" and (not vars.is_empty() or FileAccess.file_exists(path)):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			log_message.emit("Could not write %s (error %d)." % [path, FileAccess.get_open_error()], "error")
			return
		f.store_string(JSON.stringify(vars, "\t"))
		f.close()
		EditorInterface.get_resource_filesystem().scan()
	log_message.emit("Settings saved.", "info")
