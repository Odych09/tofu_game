@tool
extends RefCounted

const MASCOT_NAMES: Array[String] = ["idle", "wave", "thinking", "happy", "oops"]

static var _mascots: Dictionary = {}


const PALETTE := {
	"coral": Color(1.0, 0.45, 0.42),
	"orange": Color(1.0, 0.66, 0.25),
	"yellow": Color(1.0, 0.85, 0.35),
	"green": Color(0.4, 0.8, 0.5),
	"teal": Color(0.25, 0.8, 0.78),
	"blue": Color(0.38, 0.62, 1.0),
}


static func pop(key: String) -> Color:
	return PALETTE.get(key, accent())


static func pop_heading(text: String, key: String) -> Label:
	return label(text, 0, pop(key), true)


static func primary(b: Button, tint: Color) -> Button:
	var ink := Color(0.1, 0.12, 0.18)
	var states := {"normal": tint, "hover": tint.lightened(0.15), "pressed": tint.darkened(0.12), "focus": tint}
	for state in states:
		var sb := box(states[state], 6, Color(0, 0, 0, 0), 0, 6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(state, sb)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(color_name, ink)
	return b


static func _theme() -> Theme:
	return EditorInterface.get_editor_theme()


static func scale() -> float:
	return EditorInterface.get_editor_scale()


static func color(key: String, fallback: Color) -> Color:
	var t: Theme = _theme()
	if t != null and t.has_color(key, "Editor"):
		return t.get_color(key, "Editor")
	return fallback


static func accent() -> Color:
	return color("accent_color", Color(0.44, 0.65, 1.0))


static func base() -> Color:
	return color("base_color", Color(0.21, 0.24, 0.29))


static func dark1() -> Color:
	return color("dark_color_1", Color(0.13, 0.15, 0.18))


static func dark2() -> Color:
	return color("dark_color_2", Color(0.16, 0.18, 0.22))


static func dark3() -> Color:
	return color("dark_color_3", Color(0.2, 0.22, 0.27))


static func success() -> Color:
	return color("success_color", Color(0.45, 0.95, 0.5))


static func warning() -> Color:
	return color("warning_color", Color(1.0, 0.87, 0.4))


static func error() -> Color:
	return color("error_color", Color(1.0, 0.47, 0.42))


static func is_dark() -> bool:
	return base().get_luminance() < 0.5


static func dim_text() -> Color:
	return Color(1, 1, 1, 0.55) if is_dark() else Color(0, 0, 0, 0.55)


static func icon(icon_name: String) -> Texture2D:
	var t: Theme = _theme()
	if t != null and t.has_icon(icon_name, "EditorIcons"):
		return t.get_icon(icon_name, "EditorIcons")
	return null


static func box(bg: Color, radius: int = 3, border: Color = Color(0, 0, 0, 0), border_w: int = 0, margin: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.set_content_margin_all(margin)
	return sb


static func panel(margin: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	var border: Color = Color(1, 1, 1, 0.07) if is_dark() else Color(0, 0, 0, 0.1)
	p.add_theme_stylebox_override("panel", box(dark2(), 3, border, 1, margin))
	return p


static func card(_bg: Color = Color(0, 0, 0, 0), margin: int = 8) -> PanelContainer:
	return panel(margin)


static func label(text: String, size: int = 0, col: Color = Color(0, 0, 0, 0), bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if col.a > 0.0:
		l.add_theme_color_override("font_color", col)
	if bold:
		var t: Theme = _theme()
		if t != null and t.has_font("bold", "EditorFonts"):
			l.add_theme_font_override("font", t.get_font("bold", "EditorFonts"))
	return l


static func heading(text: String) -> Label:
	return label(text, 0, Color(0, 0, 0, 0), true)


static func note(text: String) -> Label:
	var l := label(text, 0, dim_text())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, icon_name: String = "", tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	if icon_name != "":
		var ic: Texture2D = icon(icon_name)
		if ic != null:
			b.icon = ic
	return b


static func spacer(expand: bool = true) -> Control:
	var c := Control.new()
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func vspace(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


static func pretty(text: String) -> String:
	return text.replace("_", " ").capitalize()


static func mascot_texture(pose: String) -> Texture2D:
	if _mascots.has(pose):
		return _mascots[pose]
	var path: String = DialogueSettings.addon_dir().path_join("assets/mascot/fox_%s.png" % pose)
	if not ResourceLoader.exists(path):
		return null
	var src: Texture2D = load(path) as Texture2D
	if src == null:
		return null
	var img: Image = src.get_image()
	if img == null:
		return src
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_mascots[pose] = tex
	return tex


static func mascot(pose: String, size_px: int) -> TextureRect:
	var tex: Texture2D = mascot_texture(pose)
	if tex == null:
		return null
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.custom_minimum_size = Vector2(size_px, size_px) * scale()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func empty_state(pose: String, title_text: String, body: String, size_px: int = 72) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	var fox: TextureRect = mascot(pose, size_px)
	if fox != null:
		v.add_child(fox)
	var t := heading(title_text)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var n := note(body)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size.x = 260 * scale()
	v.add_child(n)
	return v
