#this freaking script took over 10 hours, like hell nahhhh
@tool
class_name DialogueBox
extends Control

signal step_done(choice_index: int)
signal command(cmd: String, args: Array)
signal closed()

const FAST_FORWARD := 5.0
const PAUSE_SHORT := 0.12
const PAUSE_LONG := 0.28

var style: DialogueTheme
var voice: DialogueVoice
var accept_actions: Array[String] = ["ui_accept"]
var skip_action: String = "ui_cancel"
var allow_skip_typing: bool = true
var auto_advance: bool = false
var auto_delay: float = 1.2
var target_provider: Callable

var _bg: TextureRect
var _dim: ColorRect
var _stage: Control
var _flash: ColorRect
var _fade: ColorRect
var _content: Control
var _box: PanelContainer
var _frame: _Frame
var _hbox: HBoxContainer
var _portrait_holder: Control
var _portrait: TextureRect
var _text_col: VBoxContainer
var _name_inline: Label
var _text: RichTextLabel
var _choice_inline: VBoxContainer
var _tag: PanelContainer
var _tag_label: Label
var _arrow: _Arrow
var _tail: _Tail
var _choice_panel: PanelContainer
var _choice_list: VBoxContainer

var _active: bool = false
var _open: bool = false
var _typing: bool = false
var _paused: bool = false
var _choosing: bool = false
var _line: Dictionary = {}
var _speaker: DialogueSpeaker
var _mood: String = ""
var _plain: String = ""
var _total: int = 0
var _base_chars: int = 0
var _commands: Array = []
var _cmd_i: int = 0
var _progress: float = 0.0
var _speed: float = 38.0
var _speed_mult: float = 1.0
var _wait_left: float = 0.0
var _silent: bool = false
var _pitch_mult: float = 1.0
var _blip_count: int = 0
var _use_blips: bool = true
var _auto_left: float = -1.0
var _options: Array = []
var _choice_index: int = 0
var _rows: Array[Control] = []
var _shake_amp: float = 0.0
var _shake_left: float = 0.0
var _shake_total: float = 0.4
var _talk_time: float = 0.0
var _was_talking: bool = false
var _portrait_kick: float = 0.0
var _t: float = 0.0
var _box_tween: Tween
var _tag_tween: Tween
var _nvl_history: String = ""
var _nvl_entry: String = ""
var _actors: Dictionary = {}
var _focus_key: String = ""
var _bg_tex: Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func setup(p_style: DialogueTheme, p_voice: DialogueVoice) -> void:
	style = p_style if p_style else DialogueTheme.create()
	voice = p_voice
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows.clear()
	_actors.clear()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bubble := style.layout == DialogueTheme.Layout.BUBBLE
	var pad := style.padding if style.padding > 0 else int(style.font_size * 0.8)
	var m_top := int(pad * 0.85)
	var m_bottom := int(pad * 0.6)
	# Child order is the draw order: background, dim, stage, then the box layer, then the full-screen flash and fade on top.
	_build_layers()
	_build_box(pad, m_top, m_bottom)
	_build_portrait(style.box_height - 2 * style.border_width - m_top - m_bottom)
	_build_text_column(bubble)
	_build_name_tag()
	_build_tail_and_arrow()
	_build_choice_panel()
	_build_overlays()
	_nvl_history = ""


func _build_layers() -> void:
	_bg = TextureRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.visible = false
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_box(pad: int, m_top: int, m_bottom: int) -> void:
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", _frame_style(style.box_color, style.corner_radius, style.border_width))
	_content.add_child(_box)
	_apply_box_layout()
	_box.resized.connect(_apply_pivot)

	_frame = _Frame.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.color = style.inner_border_color
	_frame.width = style.inner_border_width
	_frame.inset = style.inner_border_gap
	_frame.visible = style.inner_border_width > 0 and style.box_texture == null
	_box.add_child(_frame)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", m_top)
	margin.add_theme_constant_override("margin_bottom", m_bottom)
	_box.add_child(margin)

	_hbox = HBoxContainer.new()
	_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hbox.add_theme_constant_override("separation", int(style.font_size * 0.6))
	margin.add_child(_hbox)


func _build_portrait(avail_h: int) -> void:
	var p_size := maxi(mini(style.portrait_size, avail_h), 32)
	_portrait_holder = Control.new()
	_portrait_holder.custom_minimum_size = Vector2(p_size, p_size)
	_portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_holder.visible = false
	_hbox.add_child(_portrait_holder)
	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if style.portrait_nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait_holder.add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.resized.connect(func(): _portrait.pivot_offset = Vector2(_portrait.size.x * 0.5, _portrait.size.y))
	if style.portrait_frame:
		var pf := Panel.new()
		pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0, 0, 0, 0)
		psb.border_color = style.border_color if style.border_color.a > 0.5 else style.text_color
		psb.set_border_width_all(maxi(style.border_width / 2, 2))
		pf.add_theme_stylebox_override("panel", psb)
		_portrait_holder.add_child(pf)
		pf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_text_column(bubble: bool) -> void:
	_text_col = VBoxContainer.new()
	_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_col.add_theme_constant_override("separation", 2)
	_hbox.add_child(_text_col)

	_name_inline = Label.new()
	_name_inline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_inline.add_theme_font_size_override("font_size", style.name_font_size)
	_name_inline.add_theme_font_override("font", style.get_bold_font())
	_name_inline.visible = false
	_text_col.add_child(_name_inline)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = bubble
	_text.scroll_active = false
	_text.clip_contents = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.size_flags_vertical = Control.SIZE_FILL if bubble else Control.SIZE_EXPAND_FILL
	_style_text(_text, style.font_size)
	DialogueFX.install(_text)
	_text_col.add_child(_text)

	_choice_inline = VBoxContainer.new()
	_choice_inline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_inline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choice_inline.add_theme_constant_override("separation", 0)
	_choice_inline.visible = false
	_text_col.add_child(_choice_inline)

	if bubble:
		_box.custom_minimum_size.x = style.bubble_width
		_text.custom_minimum_size.y = style.font_size * 1.4


func _build_name_tag() -> void:
	_tag = PanelContainer.new()
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.visible = false
	_content.add_child(_tag)
	var tag_margin := MarginContainer.new()
	tag_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tm := int(style.name_font_size * 0.5)
	tag_margin.add_theme_constant_override("margin_left", tm + 6)
	tag_margin.add_theme_constant_override("margin_right", tm + 6)
	tag_margin.add_theme_constant_override("margin_top", int(tm * 0.35))
	tag_margin.add_theme_constant_override("margin_bottom", int(tm * 0.35))
	_tag.add_child(tag_margin)
	_tag_label = Label.new()
	_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_label.add_theme_font_size_override("font_size", style.name_font_size)
	_tag_label.add_theme_font_override("font", style.get_bold_font())
	tag_margin.add_child(_tag_label)
	_tag.resized.connect(func(): _tag.pivot_offset = _tag.size * 0.5)


func _build_tail_and_arrow() -> void:
	_tail = _Tail.new()
	_tail.fill = style.box_color
	_tail.line = style.border_color
	_tail.line_width = float(style.border_width)
	_tail.size = Vector2(34, 26)
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.visible = false
	_content.add_child(_tail)

	_arrow = _Arrow.new()
	_arrow.color = style.arrow_color
	_arrow.outline = style.border_color if (style.border_width > 0 and style.border_color.a > 0.5) else Color(0, 0, 0, 0)
	_arrow.custom_minimum_size = Vector2(38, 30)
	_arrow.size = Vector2(38, 30)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_content.add_child(_arrow)


func _build_choice_panel() -> void:
	_choice_panel = PanelContainer.new()
	_choice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_panel.visible = false
	_choice_panel.add_theme_stylebox_override("panel", _frame_style(style.box_color, int(style.corner_radius * 0.8), style.border_width))
	_content.add_child(_choice_panel)
	var cm := MarginContainer.new()
	cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		cm.add_theme_constant_override("margin_" + k, 22)
	for k in ["top", "bottom"]:
		cm.add_theme_constant_override("margin_" + k, 14)
	_choice_panel.add_child(cm)
	_choice_list = VBoxContainer.new()
	_choice_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_list.add_theme_constant_override("separation", 6)
	cm.add_child(_choice_list)
	if style.choice_layout == DialogueTheme.ChoiceLayout.CENTERED:
		_choice_panel.custom_minimum_size.x = 380


func _build_overlays() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _apply_box_layout() -> void:
	var m := float(style.screen_margin)
	var h := float(style.box_height)
	match style.layout:
		DialogueTheme.Layout.FULLSCREEN:
			_box.anchor_left = 0.0
			_box.anchor_right = 1.0
			_box.anchor_top = 0.0
			_box.anchor_bottom = 1.0
			_box.offset_left = m
			_box.offset_right = -m
			_box.offset_top = m
			_box.offset_bottom = -m
		DialogueTheme.Layout.BUBBLE:
			_box.anchor_left = 0.0
			_box.anchor_right = 0.0
			_box.anchor_top = 0.0
			_box.anchor_bottom = 0.0
			_box.offset_left = 0.0
			_box.offset_top = 0.0
			_box.offset_right = style.bubble_width
			_box.offset_bottom = h
		_:
			var w := clampf(style.box_width, 0.2, 1.0)
			_box.anchor_left = (1.0 - w) * 0.5
			_box.anchor_right = 1.0 - (1.0 - w) * 0.5
			_box.offset_left = m
			_box.offset_right = -m
			match style.box_position:
				DialogueTheme.BoxPosition.TOP:
					_box.anchor_top = 0.0
					_box.anchor_bottom = 0.0
					_box.offset_top = m
					_box.offset_bottom = m + h
				DialogueTheme.BoxPosition.MIDDLE:
					_box.anchor_top = 0.5
					_box.anchor_bottom = 0.5
					_box.offset_top = -h * 0.5
					_box.offset_bottom = h * 0.5
				_:
					_box.anchor_top = 1.0
					_box.anchor_bottom = 1.0
					_box.offset_top = -(m + h)
					_box.offset_bottom = -m


func _apply_pivot() -> void:
	if _box == null:
		return
	var from_edge := style.open_animation == DialogueTheme.OpenAnim.SLIDE or style.layout == DialogueTheme.Layout.BUBBLE
	if from_edge:
		var top := style.box_position == DialogueTheme.BoxPosition.TOP and style.layout != DialogueTheme.Layout.BUBBLE
		_box.pivot_offset = Vector2(_box.size.x * 0.5, 0.0 if top else _box.size.y)
	else:
		_box.pivot_offset = _box.size * 0.5


func _frame_style(fill: Color, radius: int, border: int) -> StyleBox:
	if style.box_texture != null:
		var st := StyleBoxTexture.new()
		st.texture = style.box_texture
		var tm := float(style.box_texture_margin)
		st.texture_margin_left = tm
		st.texture_margin_right = tm
		st.texture_margin_top = tm
		st.texture_margin_bottom = tm
		return st
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = style.border_color
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = radius > 0
	sb.anti_aliasing_size = 0.6
	if style.hard_shadow:
		sb.shadow_color = style.shadow_color
		sb.shadow_size = maxi(style.shadow_blur, 1)
		sb.shadow_offset = style.shadow_offset
	return sb


func _style_text(label: RichTextLabel, size: int) -> void:
	label.add_theme_font_size_override("normal_font_size", size)
	label.add_theme_font_size_override("bold_font_size", size)
	label.add_theme_font_size_override("italics_font_size", size)
	label.add_theme_font_size_override("bold_italics_font_size", size)
	label.add_theme_font_size_override("mono_font_size", size)
	label.add_theme_font_override("normal_font", style.get_font())
	label.add_theme_font_override("italics_font", style.get_font())
	label.add_theme_font_override("bold_font", style.get_bold_font())
	label.add_theme_color_override("default_color", style.text_color)
	label.add_theme_color_override("font_outline_color", style.text_outline_color)
	label.add_theme_constant_override("outline_size", style.text_outline_size)
	label.add_theme_color_override("font_shadow_color", style.text_shadow_color)
	label.add_theme_constant_override("shadow_offset_x", int(style.text_shadow_offset.x))
	label.add_theme_constant_override("shadow_offset_y", int(style.text_shadow_offset.y))
	label.add_theme_constant_override("line_separation", style.line_spacing)


func show_line(line: Dictionary, speaker: DialogueSpeaker, clip: AudioStream) -> void:
	_active = true
	_choosing = false
	_paused = false
	_hide_choices()
	_arrow.hide()
	_line = line
	_speaker = speaker
	_open_box()

	_mood = String(line.get("mood", ""))
	_apply_speaker(speaker)

	var prefix := "" if bool(line.get("noprefix", false)) else style.text_prefix
	var parsed := extract_commands(prefix + String(line.get("text", "")))
	_commands = parsed["commands"]
	_cmd_i = 0
	var body: String = parsed["text"]
	if style.pop_in_letters:
		body = "[pop]" + body + "[/pop]"
	DialogueFX.reveal_times.clear()
	_base_chars = 0
	_nvl_entry = ""
	if style.layout == DialogueTheme.Layout.FULLSCREEN:
		body = _nvl_compose(body, speaker)
	_text.text = body
	_text.visible_characters = _base_chars
	_plain = _text.get_parsed_text()
	_total = _text.get_total_character_count()
	for c in _commands:
		c["index"] = int(c["index"]) + _base_chars

	var mode := String(line.get("voice_mode", ""))
	if mode == "":
		if clip != null:
			mode = "clip"
		elif speaker != null:
			mode = ["blip", "clip", "none"][speaker.voice_mode]
		else:
			mode = "blip"
	if mode == "clip" and clip == null:
		mode = "blip"
	_use_blips = mode == "blip"

	var base_speed := style.text_speed * (speaker.speed_multiplier if speaker else 1.0) * float(line.get("speed", 1.0))
	_speed = maxf(base_speed, 1.0)
	if mode == "clip":
		voice.play_clip(clip)
		var length := clip.get_length()
		var typed := maxi(_total - _base_chars, 1)
		if length > 0.5:
			_speed = clampf(float(typed) / (length * 0.9), 8.0, 90.0)
	else:
		voice.stop_clip()

	_speed_mult = 1.0
	_pitch_mult = float(line.get("pitch", 1.0))
	_silent = mode == "none"
	_blip_count = 0
	_progress = 0.0
	_wait_left = 0.0
	_auto_left = -1.0
	_typing = true

	if line.has("shake"):
		shake(float(line["shake"]), 0.35)
	if line.has("sfx"):
		command.emit("sfx", [String(line["sfx"])])

	if String(line.get("type", "say")) == "choice":
		_options = line.get("options", [])
	else:
		_options = []


func _nvl_compose(body: String, speaker: DialogueSpeaker) -> String:
	var head := ""
	if speaker != null and speaker.display_name != "":
		var col := speaker.color
		if style.box_color.get_luminance() > 0.5:
			col = col.darkened(0.45)
		head = "[color=#%s]%s[/color]  " % [col.to_html(false), speaker.display_name.replace("[", "[lb]")]
	_text.text = _nvl_history + head + body
	if _nvl_history != "" and _text.get_content_height() > int(_text.size.y):
		_nvl_history = ""
	_text.text = _nvl_history + head
	_base_chars = _text.get_total_character_count()
	_nvl_entry = head + body
	return _nvl_history + head + body


func _commit_history() -> void:
	if style.layout == DialogueTheme.Layout.FULLSCREEN and _nvl_entry != "":
		_nvl_history += _nvl_entry + "\n"
		_nvl_entry = ""


func clear_page() -> void:
	_nvl_history = ""


func _apply_speaker(speaker: DialogueSpeaker) -> void:
	var layout := style.layout
	var has_name := speaker != null and speaker.display_name != ""
	var floating := has_name and style.name_tag == DialogueTheme.NameTag.FLOATING and layout != DialogueTheme.Layout.FULLSCREEN
	var inline := has_name and style.name_tag == DialogueTheme.NameTag.INSIDE and layout != DialogueTheme.Layout.FULLSCREEN

	if floating:
		_tag_label.text = speaker.display_name
		var sb := StyleBoxFlat.new()
		sb.bg_color = speaker.color
		sb.border_color = style.border_color
		sb.set_border_width_all(maxi(style.border_width - 1, 0))
		sb.set_corner_radius_all(int(style.corner_radius * 0.7))
		sb.anti_aliasing_size = 0.6
		if style.hard_shadow:
			sb.shadow_color = style.shadow_color
			sb.shadow_size = 1
			sb.shadow_offset = style.shadow_offset * 0.5
		_tag.add_theme_stylebox_override("panel", sb)
		var lum := speaker.color.get_luminance()
		_tag_label.add_theme_color_override("font_color", Color(0.12, 0.07, 0.04) if lum > 0.5 else Color.WHITE)
		_tag.show()
		_tag.reset_size()
		_tag.pivot_offset = _tag.size * 0.5
		if _tag_tween and _tag_tween.is_valid():
			_tag_tween.kill()
		_tag.scale = Vector2(0.4, 0.4)
		_tag_tween = create_tween()
		_tag_tween.tween_property(_tag, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tag.hide()

	if inline:
		_name_inline.text = speaker.display_name
		var c := speaker.color
		if style.box_color.get_luminance() > 0.5:
			c = c.darkened(0.45)
		_name_inline.add_theme_color_override("font_color", c)
		_name_inline.show()
	else:
		_name_inline.hide()

	var side := String(_line.get("side", ""))
	if speaker != null and speaker.has_portrait() and layout == DialogueTheme.Layout.VISUAL_NOVEL:
		stage_show(speaker, side, _mood)
	_focus_key = speaker.get_key() if speaker != null else ""
	if speaker != null and _actors.has(_focus_key):
		(_actors[_focus_key] as Dictionary)["mood"] = _mood

	_set_portrait(false)
	if speaker:
		var right: bool = speaker.side == DialogueSpeaker.PortraitSide.RIGHT
		if side != "":
			right = side == "right"
		_hbox.move_child(_portrait_holder, _hbox.get_child_count() - 1 if right else 0)


func _portrait_in_box() -> bool:
	return style.layout == DialogueTheme.Layout.BOX and style.portrait_inside


func _set_portrait(talking: bool) -> void:
	var tex: Texture2D = _speaker.get_portrait(_mood, talking) if _speaker else null
	_portrait_holder.visible = _portrait_in_box() and tex != null
	_portrait.texture = tex
	if _speaker != null and _actors.has(_speaker.get_key()):
		var a: Dictionary = _actors[_speaker.get_key()]
		(a["node"] as TextureRect).texture = tex


func _open_box() -> void:
	if _open:
		return
	_open = true
	show()
	if _box_tween and _box_tween.is_valid():
		_box_tween.kill()
	_stage.modulate.a = 1.0
	_apply_pivot()
	_box.scale = Vector2.ONE
	_box.modulate.a = 1.0
	_box_tween = create_tween().set_parallel(true)
	match style.open_animation:
		DialogueTheme.OpenAnim.POP:
			_box.scale = Vector2(0.88, 0.55)
			_box.modulate.a = 0.0
			_box_tween.tween_property(_box, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_box_tween.tween_property(_box, "modulate:a", 1.0, 0.12)
		DialogueTheme.OpenAnim.FADE:
			_box.modulate.a = 0.0
			_box_tween.tween_property(_box, "modulate:a", 1.0, 0.3)
		DialogueTheme.OpenAnim.SLIDE:
			_box.scale = Vector2(1.0, 0.02)
			_box_tween.tween_property(_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_box_tween.tween_property(_dim, "color:a", style.dim_amount, 0.25)


func close() -> void:
	_active = false
	_typing = false
	_choosing = false
	_hide_choices()
	_arrow.hide()
	_tag.hide()
	_tail.hide()
	_nvl_history = ""
	_nvl_entry = ""
	if not _open:
		hide()
		closed.emit()
		return
	_open = false
	if _box_tween and _box_tween.is_valid():
		_box_tween.kill()
	var dur := 0.0 if style.open_animation == DialogueTheme.OpenAnim.NONE else 0.16
	_box_tween = create_tween().set_parallel(true)
	if dur > 0.0:
		_box_tween.tween_property(_box, "scale", Vector2(0.92, 0.7), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_box_tween.tween_property(_box, "modulate:a", 0.0, maxf(dur, 0.01))
	_box_tween.tween_property(_dim, "color:a", 0.0, maxf(dur, 0.01))
	_box_tween.tween_property(_stage, "modulate:a", 0.0, maxf(dur, 0.2))
	_box_tween.tween_property(_bg, "modulate:a", 0.0, maxf(dur, 0.2))
	_box_tween.tween_property(_fade, "color:a", 0.0, maxf(dur, 0.3))
	_box_tween.chain().tween_callback(func():
		if not _open:
			_clear_scene()
			hide()
		closed.emit())


func is_open() -> bool:
	return _open


func _stage_x(pos: String) -> float:
	match pos:
		"left": return 0.2
		"right": return 0.8
	return 0.5


func stage_show(spk: DialogueSpeaker, pos: String = "", mood: String = "", instant: bool = false) -> void:
	if spk == null:
		return
	var key := spk.get_key()
	if _actors.has(key):
		var a: Dictionary = _actors[key]
		if pos != "":
			a["pos"] = pos
		if mood != "":
			a["mood"] = mood
		a["leaving"] = false
		return
	var p := pos
	if p == "":
		match spk.side:
			DialogueSpeaker.PortraitSide.RIGHT: p = "right"
			DialogueSpeaker.PortraitSide.CENTER: p = "center"
			_: p = "left"
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if style.portrait_nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	tr.texture = spk.get_portrait(mood, false)
	_stage.add_child(tr)
	_actors[key] = {"node": tr, "spk": spk, "pos": p, "mood": mood, "x": _stage_x(p),
		"alpha": 1.0 if instant else 0.0, "slide": 0.0 if instant else 60.0, "focus": 0.0, "leaving": false}


func stage_hide(speaker_key: String) -> void:
	var key := speaker_key.strip_edges().to_lower()
	if _actors.has(key):
		(_actors[key] as Dictionary)["leaving"] = true


func _update_stage(delta: float) -> void:
	if _actors.is_empty():
		return
	var view := size
	var dead: Array = []
	for key in _actors:
		var a: Dictionary = _actors[key]
		var tr: TextureRect = a["node"]
		var spk: DialogueSpeaker = a["spk"]
		a["alpha"] = move_toward(float(a["alpha"]), 0.0 if bool(a["leaving"]) else 1.0, delta * 4.0)
		a["slide"] = move_toward(float(a["slide"]), 0.0, delta * 260.0)
		a["x"] = lerpf(float(a["x"]), _stage_x(String(a["pos"])), minf(delta * 9.0, 1.0))
		var wants_focus = _focus_key == "" or key == _focus_key
		a["focus"] = move_toward(float(a["focus"]), 1.0 if wants_focus else 0.0, delta * 5.0)
		var bright := 1.0 - style.stage_dim_inactive * (1.0 - float(a["focus"]))
		tr.modulate = Color(bright, bright, bright, float(a["alpha"]))
		var tex := tr.texture
		if tex != null:
			var h := view.y * style.stage_height * spk.stage_scale
			var w := h * float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
			tr.size = Vector2(w, h)
			tr.pivot_offset = Vector2(w * 0.5, h)
			var kick := _portrait_kick if key == _focus_key else 0.0
			tr.scale = Vector2(1.0 - kick * 0.02, 1.0 + kick * 0.035)
			tr.position = Vector2(view.x * float(a["x"]) - w * 0.5, view.y - h + float(a["slide"])) + spk.stage_offset
		if bool(a["leaving"]) and float(a["alpha"]) <= 0.01:
			dead.append(key)
	for key in dead:
		(_actors[key]["node"] as Node).queue_free()
		_actors.erase(key)


func set_background(tex: Texture2D, time: float = 0.5) -> void:
	_bg_tex = tex
	if _bg.texture != null and time > 0.0:
		var old := TextureRect.new()
		old.texture = _bg.texture
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		old.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		old.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(old)
		move_child(old, _bg.get_index() + 1)
		old.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var ot := create_tween()
		ot.tween_property(old, "modulate:a", 0.0, time)
		ot.tween_callback(old.queue_free)
	_bg.texture = tex
	_bg.visible = tex != null
	if tex != null:
		if time > 0.0:
			_bg.modulate.a = 0.0
			create_tween().tween_property(_bg, "modulate:a", 1.0, time)
		else:
			_bg.modulate.a = 1.0


func fade(to: bool, color: Color = Color.BLACK, time: float = 0.6) -> void:
	if to:
		_fade.color = Color(color.r, color.g, color.b, _fade.color.a)
	var target := 1.0 if to else 0.0
	if time <= 0.0:
		_fade.color.a = target
		return
	create_tween().tween_property(_fade, "color:a", target, time)


func _clear_scene() -> void:
	for key in _actors:
		(_actors[key]["node"] as Node).queue_free()
	_actors.clear()
	_bg.texture = null
	_bg.visible = false
	_bg_tex = null
	_bg.modulate.a = 1.0
	_stage.modulate.a = 1.0
	_fade.color.a = 0.0
	_focus_key = ""


func get_scene_state() -> Dictionary:
	var list: Array = []
	for key in _actors:
		var a: Dictionary = _actors[key]
		if not bool(a["leaving"]):
			list.append({"spk": a["spk"], "pos": a["pos"], "mood": a["mood"]})
	return {"bg": _bg_tex, "actors": list, "fade": _fade.color}


func restore_scene_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	for a in state.get("actors", []):
		stage_show(a["spk"], a["pos"], a["mood"], true)
	if state.get("bg") != null:
		set_background(state["bg"], 0.0)
	var f: Color = state.get("fade", Color(0, 0, 0, 0))
	_fade.color = f


static func extract_commands(raw: String) -> Dictionary:
	var out := ""
	var cmds: Array = []
	var visible := 0
	var i := 0
	while i < raw.length():
		var c := raw[i]
		if c == "{":
			var j := raw.find("}", i)
			if j != -1:
				var inner := raw.substr(i + 1, j - i - 1).strip_edges()
				if inner != "" and not inner.begins_with("$"):
					var parts := inner.split(" ", false)
					var args: Array = []
					for k in range(1, parts.size()):
						args.append(parts[k])
					cmds.append({"index": visible, "cmd": parts[0].to_lower(), "args": args})
					i = j + 1
					continue
		elif c == "[":
			var j := raw.find("]", i)
			if j != -1:
				var tag := raw.substr(i, j - i + 1)
				out += tag
				if tag == "[lb]" or tag == "[rb]":
					visible += 1
				i = j + 1
				continue
		out += c
		visible += 1
		i += 1
	return {"text": out, "commands": cmds}


func _run_commands_until(letter_index: int, quiet: bool) -> void:
	while _cmd_i < _commands.size() and int(_commands[_cmd_i]["index"]) <= letter_index:
		var cmd: Dictionary = _commands[_cmd_i]
		_cmd_i += 1
		_run_command(String(cmd["cmd"]), cmd["args"], quiet)
		if _paused:
			return


func _run_command(cmd: String, args: Array, quiet: bool) -> void:
	match cmd:
		"wait", "w":
			if not quiet:
				_wait_left += float(args[0]) if args.size() > 0 else 0.4
		"speed", "s":
			_speed_mult = float(args[0]) if args.size() > 0 else 1.0
		"silent":
			_silent = true
		"/silent":
			_silent = false
		"pitch":
			_pitch_mult = float(args[0]) if args.size() > 0 else 1.0
		"mood", "emote":
			_mood = String(args[0]) if args.size() > 0 else ""
			if _speaker != null and _actors.has(_speaker.get_key()):
				(_actors[_speaker.get_key()] as Dictionary)["mood"] = _mood
			_set_portrait(false)
		"pause":
			if not quiet:
				_paused = true
				_typing = false
				_show_arrow()
		"auto":
			_auto_left = float(args[0]) if args.size() > 0 else 1.0
		"shake":
			if not quiet:
				shake(float(args[0]) if args.size() > 0 else 6.0, 0.4)
				command.emit("shake", args)
		"flash":
			if not quiet:
				flash()
				command.emit("flash", args)
		"sfx":
			if not quiet:
				command.emit("sfx", args)
		"event":
			if args.size() > 0:
				command.emit("event", args)
		_:
			command.emit(cmd, args)


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	_layout_floating_parts()
	_update_shake(delta)
	_update_portrait(delta)
	_update_stage(delta)

	if _typing:
		if _wait_left > 0.0:
			_wait_left -= delta * (FAST_FORWARD if _fast() else 1.0)
		else:
			_progress += delta * _speed * _speed_mult * (FAST_FORWARD if _fast() else 1.0)
			while _progress >= 1.0 and _typing and _wait_left <= 0.0 and not _paused:
				_progress -= 1.0
				_reveal_next()
	elif _auto_left > 0.0 and not _choosing and not _paused:
		_auto_left -= delta
		if _auto_left <= 0.0:
			_advance()


func _fast() -> bool:
	return InputMap.has_action(skip_action) and Input.is_action_pressed(skip_action)


func _reveal_next() -> void:
	var shown := _text.visible_characters
	_run_commands_until(shown, false)
	if _paused or _wait_left > 0.0:
		return
	if shown >= _total:
		_finish_typing()
		return

	var ch := _plain[shown] if shown < _plain.length() else " "
	DialogueFX.reveal_times[shown] = Time.get_ticks_msec() / 1000.0
	_text.visible_characters = shown + 1

	var is_letter := ch.strip_edges() != ""
	if is_letter:
		_blip_count += 1
		if _use_blips and not _silent and _blip_count % maxi(_speaker.blip_every if _speaker else 2, 1) == 0:
			voice.play_blip(_speaker, _pitch_mult)
		_portrait_kick = 1.0
		_talk_time = 0.12
	var next := _plain[shown + 1] if shown + 1 < _plain.length() else " "
	if next == " " or next == "\n":
		match ch:
			",", ";", ":": _wait_left += PAUSE_SHORT
			".", "!", "?", "…": _wait_left += PAUSE_LONG
	if _text.visible_characters >= _total:
		_run_commands_until(_total, false)
		if not _paused and _wait_left <= 0.0:
			_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_set_portrait(false)
	if String(_line.get("type", "say")) == "choice" and not _options.is_empty():
		_show_choices()
	else:
		if float(_line.get("auto", -1.0)) > 0.0 and _auto_left <= 0.0:
			_auto_left = float(_line["auto"])
		elif auto_advance and _auto_left <= 0.0:
			_auto_left = auto_delay + float(maxi(_total - _base_chars, 0)) * 0.025
		if _auto_left <= 0.0:
			_show_arrow()


func _show_arrow() -> void:
	if style.continue_indicator != DialogueTheme.ContinueStyle.NONE:
		_arrow.show()


func _skip_typing() -> void:
	_wait_left = 0.0
	_run_commands_until(_total + 1, true)
	if _paused:
		_paused = false
	_text.visible_characters = -1
	_progress = 0.0
	_finish_typing()


func _input(event: InputEvent) -> void:
	if not _active or not _open:
		return
	if _choosing:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var mp := get_global_mouse_position()
			for i in _rows.size():
				if _rows[i].get_global_rect().has_point(mp):
					_select_choice(i)
					_confirm_choice()
					break
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
			_move_choice(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
			_move_choice(1)
			get_viewport().set_input_as_handled()
		elif _is_accept(event):
			_confirm_choice()
			get_viewport().set_input_as_handled()
		return
	if _is_accept(event):
		request_accept()
		get_viewport().set_input_as_handled()


func _is_accept(event: InputEvent) -> bool:
	for a in accept_actions:
		if InputMap.has_action(a) and event.is_action_pressed(a, false):
			return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return true
	return false


func request_accept() -> void:
	if not _active:
		return
	if _choosing:
		_confirm_choice()
	elif _paused:
		_paused = false
		_typing = true
		_arrow.hide()
	elif _typing:
		if allow_skip_typing:
			_skip_typing()
	else:
		_advance()


func _advance() -> void:
	_arrow.hide()
	_auto_left = -1.0
	voice.stop_clip()
	_commit_history()
	step_done.emit(-1)


func _clear_rows() -> void:
	for r in _rows:
		if is_instance_valid(r):
			if r.get_parent():
				r.get_parent().remove_child(r)
			r.queue_free()
	_rows.clear()


func _hide_choices() -> void:
	_clear_rows()
	if _choice_panel:
		_choice_panel.hide()
	if _choice_inline:
		_choice_inline.hide()
	if _text:
		_text.show()


func _show_choices() -> void:
	_clear_rows()
	var inside := style.choice_layout == DialogueTheme.ChoiceLayout.INSIDE_BOX
	var parent: Control = _choice_inline if inside else _choice_list
	var font_size := int(style.font_size * (1.0 if inside else 0.9))
	for i in _options.size():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_theme_constant_override("separation", 12)
		var cur := _Cursor.new()
		cur.kind = style.cursor
		cur.color = style.cursor_color
		cur.outline = style.cursor_outline_color
		cur.pixel = style.pixel_perfect
		cur.custom_minimum_size = Vector2(30, 28) if style.cursor != DialogueTheme.Cursor.NONE else Vector2(4, 28)
		cur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cur)
		var label := Label.new()
		label.text = String(_options[i].get("text", ""))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size = Vector2(0.0 if inside else 520.0, 0.0)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_font_override("font", style.get_font())
		label.add_theme_color_override("font_outline_color", style.text_outline_color)
		label.add_theme_constant_override("outline_size", style.text_outline_size)
		label.add_theme_color_override("font_shadow_color", style.text_shadow_color)
		label.add_theme_constant_override("shadow_offset_x", int(style.text_shadow_offset.x))
		label.add_theme_constant_override("shadow_offset_y", int(style.text_shadow_offset.y))
		row.add_child(label)
		row.mouse_entered.connect(_select_choice.bind(i))
		parent.add_child(row)
		_rows.append(row)
	_choice_index = 0
	_choosing = true
	_arrow.hide()
	if inside:
		_text.hide()
		_choice_inline.show()
		_choice_panel.hide()
	else:
		_choice_panel.show()
		_choice_panel.reset_size()
		_choice_panel.pivot_offset = _choice_panel.size * Vector2(1.0, 1.0)
		_choice_panel.scale = Vector2(0.6, 0.6)
		create_tween().tween_property(_choice_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_choices()


func _move_choice(step: int) -> void:
	_select_choice(posmod(_choice_index + step, _options.size()))


func _select_choice(i: int) -> void:
	if not _choosing or i == _choice_index or i < 0 or i >= _rows.size():
		return
	_choice_index = i
	_refresh_choices()
	if voice:
		voice.play_blip(_speaker, 1.5)


func _refresh_choices() -> void:
	for i in _rows.size():
		var selected := i == _choice_index
		var cur := _rows[i].get_child(0) as Control
		cur.modulate.a = 1.0 if (selected or style.cursor == DialogueTheme.Cursor.NONE) else 0.0
		var label := _rows[i].get_child(1) as Label
		label.add_theme_color_override("font_color", style.choice_selected_color if selected else style.text_color)


func _confirm_choice() -> void:
	if not _choosing:
		return
	_choosing = false
	_hide_choices()
	voice.stop_clip()
	_commit_history()
	step_done.emit(_choice_index)


func shake(amount: float, duration: float) -> void:
	_shake_amp = amount
	_shake_left = duration
	_shake_total = maxf(duration, 0.05)


func flash(strength: float = 0.8) -> void:
	_flash.color.a = strength
	create_tween().tween_property(_flash, "color:a", 0.0, 0.35)


func _update_shake(delta: float) -> void:
	if _shake_left > 0.0:
		_shake_left -= delta
		var falloff := clampf(_shake_left / _shake_total, 0.0, 1.0)
		_content.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_amp * falloff
		_stage.position = _content.position
	elif _content.position != Vector2.ZERO:
		_content.position = Vector2.ZERO
		_stage.position = Vector2.ZERO


func _update_portrait(delta: float) -> void:
	_portrait_kick = move_toward(_portrait_kick, 0.0, delta * 7.0)
	_talk_time -= delta
	var talking := _typing and _talk_time > 0.0
	if talking != _was_talking:
		_was_talking = talking
		_set_portrait(talking)
	if _portrait_holder.visible:
		var idle := sin(_t * 3.0) * 0.012
		_portrait.scale = Vector2(1.0 - _portrait_kick * 0.035 - idle * 0.5, 1.0 + _portrait_kick * 0.06 + idle)


func _bubble_anchor() -> Vector2:
	var p := Vector2(size.x * 0.5, size.y * 0.4)
	var offset := Vector2(0, -50)
	if _speaker != null:
		offset = _speaker.bubble_offset
		if target_provider.is_valid():
			var r: Variant = target_provider.call(_speaker.get_key())
			if r is Vector2:
				p = r
	return p + offset


func _layout_bubble() -> void:
	var w := float(style.bubble_width)
	var h := _box.get_combined_minimum_size().y
	_box.size = Vector2(w, h)
	var anchor := _bubble_anchor()
	var tail_h := _tail.size.y
	var m := 12.0
	var x := clampf(anchor.x - w * 0.5, m, maxf(size.x - w - m, m))
	var y := maxf(m, anchor.y - h - tail_h + float(style.border_width))
	_box.position = Vector2(x, y)
	_tail.visible = _open
	var tx := clampf(anchor.x, x + 26.0, x + w - 26.0)
	_tail.position = Vector2(tx - _tail.size.x * 0.5, y + h - float(style.border_width))


func _layout_floating_parts() -> void:
	if style.layout == DialogueTheme.Layout.BUBBLE:
		_layout_bubble()
	if _tag.visible:
		var above := style.box_position != DialogueTheme.BoxPosition.TOP or style.layout == DialogueTheme.Layout.BUBBLE
		var y := _box.position.y - _tag.size.y * 0.55
		if not above:
			y = _box.position.y + _box.size.y - _tag.size.y * 0.45
		_tag.position = Vector2(_box.position.x + 34, y)
		_tag.rotation = deg_to_rad(-2.0) if style.tilt_name_tag else 0.0
	if _arrow.visible:
		var arrow_inset := Vector2(78, 52)
		if _portrait_holder.visible and _hbox.get_child(_hbox.get_child_count() - 1) == _portrait_holder:
			arrow_inset.x += _portrait_holder.size.x + _hbox.get_theme_constant("separation")
		_arrow.position = _box.position + _box.size - arrow_inset + Vector2(0, sin(_t * 7.0) * 5.0)
	if _choice_panel.visible:
		match style.choice_layout:
			DialogueTheme.ChoiceLayout.CENTERED:
				_choice_panel.pivot_offset = _choice_panel.size * 0.5
				_choice_panel.position = (size - _choice_panel.size) * 0.5 - Vector2(0, 30)
			_:
				_choice_panel.position = Vector2(
					_box.position.x + _box.size.x - _choice_panel.size.x - 30.0,
					_box.position.y - _choice_panel.size.y - 18.0)
				if style.box_position == DialogueTheme.BoxPosition.TOP and style.layout != DialogueTheme.Layout.BUBBLE:
					_choice_panel.position.y = _box.position.y + _box.size.y + 18.0
	if _choosing and _choice_index < _rows.size():
		var cur := _rows[_choice_index].get_child(0) as Control
		cur.pivot_offset = cur.size * 0.5
		cur.scale = Vector2.ONE * (1.0 + sin(_t * 8.0) * 0.06)


func is_typing() -> bool:
	return _typing


func is_choosing() -> bool:
	return _choosing


func skip_typing() -> void:
	if _active and _typing:
		_skip_typing()


func choose(index: int) -> void:
	if not _active or String(_line.get("type", "say")) != "choice" or _options.is_empty():
		return
	if _typing or _paused:
		_skip_typing()
	if _choosing and index >= 0 and index < _options.size():
		_choice_index = index
		_refresh_choices()
		_confirm_choice()


class _Frame extends Control:
	var color: Color = Color.WHITE
	var width: int = 2
	var inset: int = 0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()
	func _draw() -> void:
		if width <= 0:
			return
		var o := float(inset) + float(width) * 0.5
		draw_rect(Rect2(Vector2(o, o), size - Vector2(o, o) * 2.0), color, false, float(width))


class _Arrow extends Control:
	var color: Color = Color(0.86, 0.12, 0.15)
	var outline: Color = Color.BLACK
	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(3, 5), Vector2(size.x - 3, 5), Vector2(size.x * 0.5, size.y - 3)])
		draw_colored_polygon(pts, color)
		if outline.a > 0.0:
			var closed_pts := pts.duplicate()
			closed_pts.append(pts[0])
			draw_polyline(closed_pts, outline, 4.0, true)


class _Tail extends Control:
	var fill: Color = Color.WHITE
	var line: Color = Color.BLACK
	var line_width: float = 4.0
	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x * 0.35, size.y)])
		draw_colored_polygon(pts, fill)
		if line_width > 0.0 and line.a > 0.0:
			draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(size.x * 0.35, size.y), Vector2(size.x, 0)]), line, line_width, true)


class _Cursor extends Control:
	var kind: int = 0
	var color: Color = Color(0.86, 0.12, 0.15)
	var outline: Color = Color.BLACK
	var pixel: bool = false
	const SOUL := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
	func _draw() -> void:
		match kind:
			DialogueTheme.Cursor.HEART:
				if pixel:
					_draw_pixel_heart()
				else:
					_draw_smooth_heart()
			DialogueTheme.Cursor.ARROW:
				var pts := PackedVector2Array([Vector2(4, 4), Vector2(size.x - 4, size.y * 0.5), Vector2(4, size.y - 4)])
				draw_colored_polygon(pts, color)
				if outline.a > 0.0:
					draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), outline, 3.0, true)
			DialogueTheme.Cursor.DASH:
				draw_rect(Rect2(4, size.y * 0.5 - 2, size.x - 10, 4), color)
	func _draw_pixel_heart() -> void:
		var cell := floorf(minf(size.x / 7.0, size.y / 6.0))
		cell = maxf(cell, 2.0)
		var origin := (size - Vector2(7.0, 6.0) * cell) * 0.5
		for y in SOUL.size():
			for x in 7:
				if SOUL[y][x] == "#":
					draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), color)
	func _draw_smooth_heart() -> void:
		var pts := PackedVector2Array()
		for i in 40:
			var a := TAU * float(i) / 40.0
			var x := 16.0 * pow(sin(a), 3.0)
			var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
			pts.append(Vector2(x, y) * (minf(size.x, size.y) / 36.0) + size * 0.5 + Vector2(0, 1))
		draw_colored_polygon(pts, color)
		if outline.a > 0.0:
			var closed_pts := pts.duplicate()
			closed_pts.append(pts[0])
			draw_polyline(closed_pts, outline, 3.0, true)
