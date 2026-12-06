@tool
extends "resource_page.gd"

const Form := preload("form_builder.gd")

var _form: Form
var _portrait_box: VBoxContainer
var _preview_tex: TextureRect
var _preview_mood: OptionButton
var _preview_talk: CheckButton
var _voice: DialogueVoice
var _speaking: bool = false
var _preview_name: Label
var _blip_box: VBoxContainer
var _import_dialog: EditorFileDialog
var _stage_preview: Control

const SCHEMA := [
	{"section": "Identity"},
	{"prop": "display_name", "type": "string", "tip": "Shown on the name tag. This is also how .dlg files refer to the character."},
	{"prop": "id", "type": "string", "placeholder": "(same as the name)", "tip": "Optional shorter key, e.g. 'fenn'. Leave empty to use the display name."},
	{"prop": "color", "type": "color", "label": "Name colour"},
	{"prop": "notes", "type": "text"},

	{"section": "Voice"},
	{"prop": "voice_mode", "type": "enum", "options": ["Beeps (blips)", "Voice clips", "Silent"]},
	{"prop": "blip_wave", "type": "enum", "options": ["Square", "Triangle", "Sine", "Noise"]},
	{"prop": "blip_frequency", "type": "float", "min": 80, "max": 1200, "step": 1},
	{"prop": "blip_pitch", "type": "float", "min": 0.25, "max": 3.0, "step": 0.01},
	{"prop": "blip_pitch_variance", "type": "float", "min": 0.0, "max": 0.5, "step": 0.01},
	{"prop": "blip_every", "type": "int", "min": 1, "max": 6, "tip": "One blip every N letters."},
	{"prop": "blip_volume_db", "type": "float", "min": -30, "max": 6, "step": 0.5},
	{"prop": "speed_multiplier", "type": "float", "min": 0.1, "max": 4.0, "step": 0.05, "tip": "Makes this character type faster or slower."},

	{"section": "Portrait & stage"},
	{"prop": "side", "type": "enum", "options": ["Left", "Right", "Centre"]},
	{"prop": "default_mood", "type": "string"},
	{"prop": "stage_scale", "type": "float", "min": 0.3, "max": 2.0, "step": 0.01, "tip": "Visual novel: size of this character's sprite."},
	{"prop": "stage_offset", "type": "vec2", "tip": "Visual novel: nudge the sprite in pixels."},
	{"prop": "bubble_offset", "type": "vec2", "tip": "Speech bubble: offset from the node registered with DialFox.register_target()."},
]


func _script_class() -> String: return "DialogueSpeaker"


func _singular() -> String: return "character"


func _default_folder() -> String:
	var folders := DialogueSettings.get_speaker_folders()
	return folders[0] if not folders.is_empty() else "res://dialogue/speakers"


func _new_resource(target_path: String) -> Resource:
	var s := DialogueSpeaker.new()
	var base := target_path.get_file().get_basename().replace("new_character", "character")
	s.id = base.to_lower()
	s.display_name = base.capitalize()
	s.color = Color.from_hsv(randf(), 0.45, 1.0)
	return s


func _accepts(res: Resource) -> bool:
	return res is DialogueSpeaker


func _speaker() -> DialogueSpeaker:
	return resource as DialogueSpeaker


func _clear_editor() -> void:
	_form.build(null, [])
	for c in _portrait_box.get_children():
		_portrait_box.remove_child(c)
		c.queue_free()
	for c in _blip_box.get_children():
		_blip_box.remove_child(c)
		c.queue_free()
	_preview_tex.texture = null
	_preview_name.text = "Preview"


func _prepare_copy(copy: Resource) -> void:
	var s := copy as DialogueSpeaker
	s.display_name += " Copy"
	if s.id != "":
		s.id += "_copy"


func _item_text(res: Resource, p: String) -> String:
	if res is DialogueSpeaker:
		var s := res as DialogueSpeaker
		return "%s  (%s)" % [s.display_name, s.get_key()]
	return p.get_file()


func _item_icon(res: Resource) -> Texture2D:
	if res is DialogueSpeaker:
		var s := res as DialogueSpeaker
		for tex in s.portraits.values():
			if tex != null:
				return tex
	return Style.icon("Node")


func _build_side(side_box: VBoxContainer) -> void:
	var card := Style.panel()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	_preview_name = Style.heading("Preview")
	_preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_preview_name)
	_preview_tex = TextureRect.new()
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_tex.custom_minimum_size = Vector2(200, 200)
	v.add_child(_preview_tex)
	var row := HBoxContainer.new()
	v.add_child(row)
	_preview_mood = OptionButton.new()
	_preview_mood.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_mood.item_selected.connect(func(_i: int): _update_preview())
	row.add_child(_preview_mood)
	_preview_talk = CheckButton.new()
	_preview_talk.text = "Mouth open"
	_preview_talk.toggled.connect(func(_on: bool): _update_preview())
	row.add_child(_preview_talk)
	v.add_child(Style.label("Stage position (visual novel)", 0, Style.dim_text()))
	_stage_preview = _StagePreview.new()
	_stage_preview.custom_minimum_size = Vector2(0, 96 * Style.scale())
	v.add_child(_stage_preview)
	var voice_btn := Style.button("Test voice", "AudioStreamPlayer", "Play a few blips with this character's voice settings")
	voice_btn.pressed.connect(_test_voice)
	v.add_child(voice_btn)
	_voice = DialogueVoice.new()
	add_child(_voice)


func _ready() -> void:
	super._ready()
	_form = Form.new()
	_form.changed.connect(func(_p: String): mark_dirty())
	_editor_box.add_child(_form)

	var sect := _simple_section("Your own blip sounds (optional)")
	_blip_box = VBoxContainer.new()
	sect.add_child(_blip_box)
	var add_blip := Style.button("Add sound", "Add")
	add_blip.pressed.connect(func():
		var cur: DialogueSpeaker = _speaker()
		if cur == null:
			return
		cur.blip_sounds.append(null)
		_rebuild_blips()
		mark_dirty())
	sect.add_child(add_blip)

	var psect := _simple_section("Portraits")
	psect.add_child(Style.note("One picture per mood. Add \"happy_talk\" next to \"happy\" for a mouth-open frame that plays while the character talks. In .dlg:  Fenn (happy): Hi!"))
	_portrait_box = VBoxContainer.new()
	_portrait_box.add_theme_constant_override("separation", 6)
	psect.add_child(_portrait_box)
	var quick := HFlowContainer.new()
	psect.add_child(quick)
	var add := Style.button("Add mood", "Add")
	add.pressed.connect(func(): _add_mood(""))
	quick.add_child(add)
	var import_btn := Style.button("Import images...", "Load", "Pick several pictures at once. Moods are named from the file names: fenn_happy.png becomes 'happy'.")
	import_btn.pressed.connect(func(): _import_dialog.popup_centered_ratio(0.6))
	quick.add_child(import_btn)
	_import_dialog = EditorFileDialog.new()
	_import_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_import_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILES
	_import_dialog.title = "Import portraits"
	_import_dialog.add_filter("*.png, *.webp, *.jpg, *.jpeg, *.svg", "Images")
	_import_dialog.files_selected.connect(_import_portraits)
	add_child(_import_dialog)
	for m in ["neutral", "happy", "sad", "angry", "surprised"]:
		var b := Button.new()
		b.text = "+ " + m
		b.pressed.connect(_add_mood.bind(m))
		quick.add_child(b)


func _simple_section(title: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	_editor_box.add_child(wrap)
	var l := Style.heading(title)
	wrap.add_child(l)
	wrap.add_child(HSeparator.new())
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	wrap.add_child(body)
	return body


func _open_resource(res: Resource) -> void:
	if not res is DialogueSpeaker:
		return
	_form.build(res, SCHEMA)
	_rebuild_portraits()
	_rebuild_blips()
	_update_preview()


func _rebuild_portraits() -> void:
	for c in _portrait_box.get_children():
		_portrait_box.remove_child(c)
		c.queue_free()
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	for mood in s.portraits:
		_add_portrait_row(String(mood), s.portraits[mood])
	_refresh_mood_list()


func _add_portrait_row(mood: String, tex: Texture2D) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var thumb := TextureRect.new()
	thumb.texture = tex
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thumb.custom_minimum_size = Vector2(40, 40) * Style.scale()
	row.add_child(thumb)
	var name_edit := LineEdit.new()
	name_edit.text = mood
	name_edit.placeholder_text = "mood"
	name_edit.custom_minimum_size.x = 100 * Style.scale()
	name_edit.text_changed.connect(func(_t: String): _commit_portraits())
	row.add_child(name_edit)
	var picker := EditorResourcePicker.new()
	picker.base_type = "Texture2D"
	picker.edited_resource = tex
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.resource_changed.connect(func(r: Resource):
		thumb.texture = r as Texture2D
		_commit_portraits())
	row.add_child(picker)
	var del := Style.button("", "Remove", "Remove this mood")
	del.pressed.connect(func():
		_portrait_box.remove_child(row)
		row.queue_free()
		_commit_portraits.call_deferred())
	row.add_child(del)
	_portrait_box.add_child(row)


func _import_portraits(files: PackedStringArray) -> void:
	var sp: DialogueSpeaker = _speaker()
	if sp == null:
		return
	var prefixes: Array[String] = [sp.get_key() + "_", sp.display_name.to_lower() + "_"]
	var existing: Dictionary = {}
	for row in _portrait_box.get_children():
		if not row.is_queued_for_deletion():
			existing[(row.get_child(1) as LineEdit).text.strip_edges()] = row
	var added := 0
	for f in files:
		var tex: Texture2D = load(f) as Texture2D
		if tex == null:
			log_message.emit("Could not load %s as a picture." % f, "warning")
			continue
		var mood_name: String = f.get_file().get_basename().to_lower()
		for pre in prefixes:
			if mood_name.begins_with(pre) and mood_name.length() > pre.length():
				mood_name = mood_name.trim_prefix(pre)
				break
		if existing.has(mood_name):
			var row: Control = existing[mood_name]
			(row.get_child(2) as EditorResourcePicker).edited_resource = tex
			(row.get_child(0) as TextureRect).texture = tex
		else:
			_add_portrait_row(mood_name, tex)
		added += 1
	_commit_portraits()
	log_message.emit("Imported %d picture(s) as moods." % added, "info")


func _add_mood(mood: String) -> void:
	if resource == null:
		return
	_add_portrait_row(mood, null)
	if mood != "" and not mood.ends_with("_talk"):
		pass
	_commit_portraits()


func _commit_portraits() -> void:
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	var d: Dictionary[String, Texture2D] = {}
	for row in _portrait_box.get_children():
		if row.is_queued_for_deletion():
			continue
		var n := (row.get_child(1) as LineEdit).text.strip_edges()
		var tex := (row.get_child(2) as EditorResourcePicker).edited_resource as Texture2D
		if n != "":
			d[n] = tex
	s.portraits = d
	s.emit_changed()
	_refresh_mood_list()
	mark_dirty()


func _refresh_mood_list() -> void:
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	var keep := _preview_mood.get_item_text(_preview_mood.selected) if _preview_mood.selected >= 0 else ""
	_preview_mood.clear()
	for mood in s.portraits:
		if not String(mood).ends_with("_talk"):
			_preview_mood.add_item(String(mood))
			if String(mood) == keep:
				_preview_mood.select(_preview_mood.item_count - 1)
	_update_preview()


func _update_preview() -> void:
	if resource == null or _preview_tex == null:
		return
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	_preview_name.text = s.display_name
	_preview_name.add_theme_color_override("font_color", s.color)
	var mood := _preview_mood.get_item_text(_preview_mood.selected) if _preview_mood.selected >= 0 else s.default_mood
	_preview_tex.texture = s.get_portrait(mood, _preview_talk.button_pressed)
	if _stage_preview != null:
		var sv: _StagePreview = _stage_preview as _StagePreview
		sv.texture = s.get_portrait(mood, false)
		sv.side = s.side
		sv.size_mul = s.stage_scale
		sv.offset = s.stage_offset
		sv.queue_redraw()


func _rebuild_blips() -> void:
	for c in _blip_box.get_children():
		_blip_box.remove_child(c)
		c.queue_free()
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	for i in s.blip_sounds.size():
		var row := HBoxContainer.new()
		var picker := EditorResourcePicker.new()
		picker.base_type = "AudioStream"
		picker.edited_resource = s.blip_sounds[i]
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.resource_changed.connect(func(r: Resource):
			s.blip_sounds[i] = r as AudioStream
			mark_dirty())
		row.add_child(picker)
		var del := Style.button("", "Remove")
		del.pressed.connect(func():
			s.blip_sounds.remove_at(i)
			_rebuild_blips.call_deferred()
			mark_dirty())
		row.add_child(del)
		_blip_box.add_child(row)


func _test_voice() -> void:
	var s: DialogueSpeaker = _speaker()
	if s == null or _speaking:
		return
	_speaking = true
	for i in 14:
		if not is_inside_tree():
			break
		_voice.play_blip(s)
		await get_tree().create_timer(0.07 * s.blip_every).timeout
	_speaking = false


func _check(out: Array) -> void:
	var s: DialogueSpeaker = _speaker()
	if s == null:
		return
	if s.display_name.strip_edges() == "" or s.display_name == "???":
		out.append({"severity": "warning", "message": "display_name is empty / still '???': this is what shows on the name tag."})
	for mood in s.portraits:
		if s.portraits[mood] == null:
			out.append({"severity": "warning", "message": "Portrait '%s' has no picture assigned." % mood})
		elif String(mood).ends_with("_talk") and not s.portraits.has(String(mood).trim_suffix("_talk")):
			out.append({"severity": "info", "message": "'%s' has a talking frame but no base portrait '%s'." % [mood, String(mood).trim_suffix("_talk")]})
	if not s.portraits.is_empty() and not s.portraits.has(s.default_mood):
		out.append({"severity": "warning", "message": "default_mood '%s' is not one of the portraits." % s.default_mood})
	for i in s.blip_sounds.size():
		if s.blip_sounds[i] == null:
			out.append({"severity": "warning", "message": "blip_sounds[%d] is empty." % i})
	var folders := DialogueSettings.get_speaker_folders()
	if not folders.has(path.get_base_dir()):
		out.append({"severity": "info", "message": "This file is not in a speaker folder (%s). The game only knows it after DialFox.register_speaker()." % ", ".join(folders)})


class _StagePreview extends Control:
	var texture: Texture2D
	var side: int = 0
	var size_mul: float = 1.0
	var offset: Vector2 = Vector2.ZERO
	func _draw() -> void:
		var h: float = size.y
		var w: float = h * 16.0 / 9.0
		var rect := Rect2(Vector2((size.x - w) * 0.5, 0.0), Vector2(w, h))
		draw_rect(rect, Color(0.42, 0.78, 1.0, 0.35))
		draw_rect(rect, Color(0.38, 0.62, 1.0, 0.8), false, 2.0)
		if texture == null:
			return
		var sprite_h: float = h * 0.62 * size_mul
		var sprite_w: float = sprite_h * float(texture.get_width()) / maxf(float(texture.get_height()), 1.0)
		var cx: float = [0.2, 0.8, 0.5][side]
		var k: float = h / 540.0
		var pos := Vector2(rect.position.x + w * cx - sprite_w * 0.5, rect.position.y + h - sprite_h) + offset * k
		draw_texture_rect(texture, Rect2(pos, Vector2(sprite_w, sprite_h)), false)
