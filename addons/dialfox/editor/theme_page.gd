@tool
extends "resource_page.gd"

const Form := preload("form_builder.gd")
const Preview := preload("dialogue_preview.gd")

var _form: Form
var _advanced: bool = false
var _advanced_toggle: CheckButton
var _preview: Preview
var _preset_row: HFlowContainer
var _debounce: Timer

const LAYOUT_NAMES := ["Classic box", "Visual novel (stage)", "Full-screen novel page", "Speech bubble"]

const SCHEMA := [
	{"section": "Layout"},
	{"prop": "layout", "type": "enum", "options": LAYOUT_NAMES, "tip": "Classic box, visual novel with character sprites, novel page, or a speech bubble that follows a character."},
	{"prop": "box_position", "type": "enum", "options": ["Bottom", "Middle", "Top"]},
	{"prop": "box_width", "adv": true, "type": "float", "min": 0.2, "max": 1.0, "step": 0.01, "tip": "Fraction of the screen width."},
	{"prop": "box_height", "type": "int", "min": 80, "max": 700},
	{"prop": "screen_margin", "adv": true, "type": "int", "min": 0, "max": 200},
	{"prop": "open_animation", "adv": true, "type": "enum", "options": ["Pop", "Fade", "Slide", "None (instant)"]},
	{"prop": "dim_amount", "adv": true, "type": "float", "min": 0.0, "max": 1.0, "step": 0.01, "tip": "Darkens the game behind the box."},
	{"prop": "bubble_width", "adv": true, "type": "int", "min": 160, "max": 900, "tip": "Only used by the speech bubble layout."},

	{"section": "Box"},
	{"prop": "box_color", "type": "color", "label": "Fill colour"},
	{"prop": "border_color", "type": "color"},
	{"prop": "border_width", "type": "int", "min": 0, "max": 24},
	{"prop": "corner_radius", "type": "int", "min": 0, "max": 80},
	{"prop": "inner_border_color", "adv": true, "type": "color", "label": "Inner frame colour"},
	{"prop": "inner_border_width", "adv": true, "type": "int", "min": 0, "max": 12, "label": "Inner frame width", "tip": "A second thin frame inside the border. 0 = off."},
	{"prop": "inner_border_gap", "adv": true, "type": "int", "min": 0, "max": 24, "label": "Inner frame gap"},
	{"prop": "hard_shadow", "adv": true, "type": "bool"},
	{"prop": "shadow_offset", "adv": true, "type": "vec2"},
	{"prop": "shadow_color", "adv": true, "type": "color"},
	{"prop": "box_texture", "adv": true, "type": "resource", "base": "Texture2D", "label": "9-slice picture", "tip": "Use your own box artwork instead of the drawn box."},
	{"prop": "box_texture_margin", "adv": true, "type": "int", "min": 1, "max": 128, "label": "9-slice margin"},

	{"section": "Text"},
	{"prop": "bundled_font", "type": "enum", "options": ["Gorditas (rounded)", "Dialogue Pixel", "Godot default"]},
	{"prop": "font", "type": "resource", "base": "Font", "label": "Your own font", "tip": "Overrides the choice above."},
	{"prop": "bold_font", "adv": true, "type": "resource", "base": "Font"},
	{"prop": "pixel_perfect", "type": "bool", "tip": "No smoothing, so pixel fonts stay sharp. Use sizes 20 / 30 / 40 / 50 with the Dialogue Pixel font."},
	{"prop": "font_size", "type": "int", "min": 8, "max": 120},
	{"prop": "text_color", "type": "color"},
	{"prop": "text_outline_color", "adv": true, "type": "color", "label": "Outline colour"},
	{"prop": "text_outline_size", "adv": true, "type": "int", "min": 0, "max": 24, "label": "Outline size"},
	{"prop": "text_shadow_color", "adv": true, "type": "color", "label": "Shadow colour"},
	{"prop": "text_shadow_offset", "adv": true, "type": "vec2", "label": "Shadow offset"},
	{"prop": "line_spacing", "adv": true, "type": "int", "min": -10, "max": 40},
	{"prop": "text_speed", "type": "float", "min": 1, "max": 200, "step": 1, "tip": "Characters per second."},
	{"prop": "pop_in_letters", "adv": true, "type": "bool", "tip": "Each letter bounces in as it appears."},
	{"prop": "text_prefix", "type": "string", "placeholder": "e.g.  * ", "tip": "Put \"* \" for the Undertale look. A line can opt out with the (noprefix) tag."},
	{"prop": "padding", "adv": true, "type": "int", "min": 0, "max": 80, "tip": "0 = automatic."},

	{"section": "Name tag & portrait"},
	{"prop": "name_tag", "type": "enum", "options": ["Floating tag", "Inside the box", "None"]},
	{"prop": "name_font_size", "adv": true, "type": "int", "min": 8, "max": 100},
	{"prop": "tilt_name_tag", "adv": true, "type": "bool"},
	{"prop": "portrait_inside", "type": "bool", "tip": "Portrait inside the box (classic layout). Turn off to hide it, or use the visual novel layout for sprites on a stage."},
	{"prop": "portrait_size", "type": "int", "min": 32, "max": 400},
	{"prop": "portrait_frame", "adv": true, "type": "bool"},
	{"prop": "portrait_nearest", "type": "bool", "label": "Crisp pixel art", "tip": "Sharp scaling for pixel-art portraits and sprites."},
	{"prop": "stage_height", "adv": true, "type": "float", "min": 0.2, "max": 1.2, "step": 0.01, "tip": "Visual novel: sprite height as a fraction of the screen."},
	{"prop": "stage_dim_inactive", "adv": true, "type": "float", "min": 0.0, "max": 0.9, "step": 0.01, "tip": "Visual novel: how much darker the characters who are not talking get."},

	{"section": "Choices & indicators"},
	{"prop": "cursor", "type": "enum", "options": ["Heart (soul)", "Arrow", "Dash", "None"]},
	{"prop": "cursor_color", "type": "color"},
	{"prop": "cursor_outline_color", "adv": true, "type": "color"},
	{"prop": "choice_selected_color", "type": "color"},
	{"prop": "choice_layout", "type": "enum", "options": ["Floating panel", "Inside the box", "Centred on screen"]},
	{"prop": "continue_indicator", "adv": true, "type": "enum", "options": ["Bouncing triangle", "None"]},
	{"prop": "arrow_color", "adv": true, "type": "color"},
]


func _script_class() -> String: return "DialogueTheme"


func _singular() -> String: return "theme"


func _default_folder() -> String:
	var folders := DialogueSettings.get_theme_folders()
	return folders[0] if not folders.is_empty() else "res://dialogue/themes"


func _new_resource(_target_path: String) -> Resource:
	return DialogueTheme.create(DialogueTheme.Preset.CARTOON)


func _accepts(res: Resource) -> bool:
	return res is DialogueTheme


func _theme() -> DialogueTheme:
	return resource as DialogueTheme


func _clear_editor() -> void:
	_form.build(null, [])


func _item_text(_res: Resource, p: String) -> String:
	return Style.pretty(p.get_file().get_basename())


func _build_side(side_box: VBoxContainer) -> void:
	_preview = Preview.new()
	_preview.compact = true
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_box.add_child(_preview)
	_preview.log_message.connect(func(t: String, s: String): log_message.emit(t, s))
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = 0.2
	_debounce.timeout.connect(func(): _preview.touch())
	add_child(_debounce)
	_side.custom_minimum_size.x = 420


func _ready() -> void:
	super._ready()
	var card := Style.panel()
	var box := VBoxContainer.new()
	card.add_child(box)
	box.add_child(Style.heading("Start from a preset"))
	box.add_child(Style.note("Applies the preset's look to this theme (your own fonts stay). Then tweak anything below."))
	_preset_row = HFlowContainer.new()
	_preset_row.add_theme_constant_override("h_separation", 6)
	_preset_row.add_theme_constant_override("v_separation", 6)
	box.add_child(_preset_row)
	for i in DialogueTheme.Preset.keys().size():
		var b := Button.new()
		b.text = DialogueTheme.preset_name(i)
		b.tooltip_text = DialogueTheme.preset_description(i)
		b.pressed.connect(_apply_preset.bind(i))
		_preset_row.add_child(b)
	_editor_box.add_child(card)
	_advanced_toggle = CheckButton.new()
	_advanced_toggle.text = "Show all settings"
	_advanced_toggle.tooltip_text = "Off: the settings most themes need. On: everything (shadows, inner frame, stage, cursor outline...)."
	_advanced_toggle.toggled.connect(func(on: bool):
		_advanced = on
		var dt: DialogueTheme = _theme()
		if dt != null:
			_form.show_advanced = on
			_form.build(dt, SCHEMA))
	_editor_box.add_child(_advanced_toggle)
	_form = Form.new()
	_form.changed.connect(_on_form_changed)
	_editor_box.add_child(_form)
	_preview.refresh_project_themes([])


func _open_resource(res: Resource) -> void:
	var dt: DialogueTheme = res as DialogueTheme
	if dt == null:
		return
	_form.show_advanced = _advanced
	_form.build(dt, SCHEMA)
	_preview.use_theme(dt, path)


func _on_form_changed(_prop: String) -> void:
	mark_dirty()
	_debounce.start()


func _apply_preset(preset: int) -> void:
	var dt: DialogueTheme = _theme()
	if dt == null:
		return
	dt.apply_preset(preset as DialogueTheme.Preset)
	_form.refresh()
	mark_dirty()
	_preview.touch()


func _check(out: Array) -> void:
	var t: DialogueTheme = _theme()
	if t == null:
		return
	if t.text_color.a <= 0.0:
		out.append({"severity": "warning", "message": "The text colour is fully transparent: nothing will be readable."})
	if t.box_texture == null and t.box_color.a > 0.6:
		var ratio: float = _contrast(t.text_color, t.box_color)
		if ratio < 3.0:
			out.append({"severity": "warning", "message": "Text and box colours are very similar (contrast %.1f:1). Aim for at least 4.5:1 so it is easy to read." % ratio})
	if t.font_size < 18 and not (t.bundled_font == DialogueTheme.BundledFont.PIXEL and t.font == null):
		out.append({"severity": "info", "message": "A font size under 18 can be hard to read on small screens."})
	if t.font != null and not (t.font is FontFile or t.font is FontVariation or t.font is SystemFont):
		out.append({"severity": "warning", "message": "The chosen font resource is of an unusual type."})
	if t.layout == DialogueTheme.Layout.VISUAL_NOVEL and t.stage_height > 0.9:
		out.append({"severity": "info", "message": "stage_height above 0.9 makes character sprites cover most of the screen."})
	if t.layout == DialogueTheme.Layout.BUBBLE and t.choice_layout == DialogueTheme.ChoiceLayout.INSIDE_BOX:
		out.append({"severity": "info", "message": "Choices 'inside the box' are cramped in a speech bubble; 'floating' reads better."})
	if t.portrait_inside and t.layout == DialogueTheme.Layout.BOX and t.portrait_size > t.box_height - 40:
		out.append({"severity": "info", "message": "The portrait is taller than the box allows: it is shrunk to fit. Raise box_height or lower portrait_size."})
	if t.pixel_perfect and t.bundled_font == DialogueTheme.BundledFont.PIXEL and t.font == null and t.font_size % 10 != 0:
		out.append({"severity": "info", "message": "The Dialogue Pixel font is sharpest at sizes 20 / 30 / 40 / 50 (now %d)." % t.font_size})
	if t.layout == DialogueTheme.Layout.BOX and not t.portrait_inside:
		out.append({"severity": "info", "message": "portrait_inside is off: portraits are hidden in the classic layout."})
	if t.box_texture != null:
		out.append({"severity": "info", "message": "A 9-slice picture is set: box colour / border settings are ignored."})


static func _contrast(a: Color, b: Color) -> float:
	var la: float = _rel_luminance(a)
	var lb: float = _rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_luminance(c: Color) -> float:
	var lin := func(v: float) -> float:
		return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(lin.call(c.r)) + 0.7152 * float(lin.call(c.g)) + 0.0722 * float(lin.call(c.b))
