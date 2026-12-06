#here all the beautifuls themes are made, thx god godot themes are so easy to edit and customise!!

@tool
class_name DialogueTheme
extends Resource

enum Preset { CARTOON, UNDERTALE, DELTARUNE, SOFT, VISUAL_NOVEL, NOVEL, CLASSIC_RPG, TERMINAL, PARCHMENT, BUBBLE }
enum Layout { BOX, VISUAL_NOVEL, FULLSCREEN, BUBBLE }
enum BoxPosition { BOTTOM, MIDDLE, TOP }
enum NameTag { FLOATING, INSIDE, NONE }
enum Cursor { HEART, ARROW, DASH, NONE }
enum ContinueStyle { TRIANGLE, NONE }
enum ChoiceLayout { FLOATING, INSIDE_BOX, CENTERED }
enum OpenAnim { POP, FADE, SLIDE, NONE }
enum BundledFont { GORDITAS, PIXEL, ENGINE_DEFAULT }

@export_group("Layout")
@export var layout: Layout = Layout.BOX
@export var box_position: BoxPosition = BoxPosition.BOTTOM
@export_range(0.2, 1.0, 0.01) var box_width: float = 1.0
@export_range(80, 700) var box_height: int = 220
@export_range(0, 200) var screen_margin: int = 36
@export var open_animation: OpenAnim = OpenAnim.POP
@export_range(0.0, 1.0) var dim_amount: float = 0.0

@export_group("Box")
@export var box_color: Color = Color(0.996, 0.961, 0.9, 1)
@export var border_color: Color = Color(0.16, 0.26, 0.52, 1)
@export_range(0, 24) var border_width: int = 5
@export_range(0, 80) var corner_radius: int = 30
@export var inner_border_color: Color = Color(0.93, 0.8, 0.62, 1)
@export_range(0, 12) var inner_border_width: int = 2
@export_range(0, 24) var inner_border_gap: int = 8
@export var hard_shadow: bool = true
@export var shadow_offset: Vector2 = Vector2(0, 10)
@export var shadow_color: Color = Color(0.1, 0.18, 0.4, 0.32)
@export_range(0, 48) var shadow_blur: int = 22
@export var box_texture: Texture2D
@export_range(1, 128) var box_texture_margin: int = 16

@export_group("Text")
@export var bundled_font: BundledFont = BundledFont.GORDITAS
@export var font: Font
@export var bold_font: Font
@export var pixel_perfect: bool = false
@export_range(8, 120) var font_size: int = 34
@export var text_color: Color = Color(0.1, 0.12, 0.18, 1)
@export var text_outline_color: Color = Color(0, 0, 0, 1)
@export_range(0, 24) var text_outline_size: int = 0
@export var text_shadow_color: Color = Color(0, 0, 0, 0)
@export var text_shadow_offset: Vector2 = Vector2(2, 2)
@export_range(-10, 40) var line_spacing: int = 0
@export_range(1.0, 200.0) var text_speed: float = 38.0
@export var pop_in_letters: bool = true
@export var text_prefix: String = ""
@export_range(0, 80) var padding: int = 0

@export_group("Name & Portrait")
@export var name_tag: NameTag = NameTag.FLOATING
@export_range(8, 100) var name_font_size: int = 28
@export var tilt_name_tag: bool = true
@export var portrait_inside: bool = true
@export_range(32, 400) var portrait_size: int = 150
@export var portrait_frame: bool = false
@export var portrait_nearest: bool = false
@export_range(0.2, 1.2, 0.01) var stage_height: float = 0.8
@export_range(0.0, 0.9, 0.01) var stage_dim_inactive: float = 0.45

@export_group("Choices & Indicators")
@export var cursor: Cursor = Cursor.HEART
@export var cursor_color: Color = Color(0.93, 0.36, 0.4, 1)
@export var cursor_outline_color: Color = Color(0, 0, 0, 1)
@export var choice_selected_color: Color = Color(0.93, 0.36, 0.4, 1)
@export var choice_layout: ChoiceLayout = ChoiceLayout.FLOATING
@export var continue_indicator: ContinueStyle = ContinueStyle.TRIANGLE
@export var arrow_color: Color = Color(0.93, 0.36, 0.4, 1)

@export_group("Speech Bubble")
@export_range(160, 900) var bubble_width: int = 420


static var _font_cache: Dictionary = {}


func get_font() -> Font:
	if font != null:
		return _finish_font(font, "custom_%d" % font.get_instance_id())
	return _bundled(false)


func get_bold_font() -> Font:
	if bold_font != null:
		return _finish_font(bold_font, "custom_%d" % bold_font.get_instance_id())
	if font != null:
		return get_font()
	return _bundled(true)


func _bundled(bold: bool) -> Font:
	match bundled_font:
		BundledFont.PIXEL:
			return _finish_font(_load_bundled("DialoguePixel-Bold.ttf" if bold else "DialoguePixel-Regular.ttf"), "pixel_%s" % bold)
		BundledFont.ENGINE_DEFAULT:
			return _finish_font(ThemeDB.fallback_font, "engine")
		_:
			return _finish_font(_load_bundled("Gorditas-Bold.ttf" if bold else "Gorditas-Regular.ttf"), "gord_%s" % bold)


func _load_bundled(file_name: String) -> Font:
	var script_path := (get_script() as Script).resource_path
	var path := script_path.get_base_dir().path_join("../resources/fonts").path_join(file_name).simplify_path()
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Font:
			return res
	return ThemeDB.fallback_font


func _finish_font(f: Font, key: String) -> Font:
	if not pixel_perfect or not (f is FontFile):
		return f
	var ck := key + "_px"
	if _font_cache.has(ck):
		return _font_cache[ck]
	var copy := (f as FontFile).duplicate() as FontFile
	copy.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	copy.hinting = TextServer.HINTING_NONE
	copy.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_font_cache[ck] = copy
	return copy


static func create(preset: Preset = Preset.CARTOON) -> DialogueTheme:
	var t := DialogueTheme.new()
	t.apply_preset(preset)
	return t


func apply_preset(preset: Preset) -> void:
	var values := preset_values(preset)
	for key in values:
		set(key, values[key])
	emit_changed()


static func preset_name(preset: int) -> String:
	return String(Preset.keys()[preset]).capitalize()


static func preset_description(preset: int) -> String:
	match preset:
		Preset.CARTOON: return "Chunky rounded comic box with a tilted name tag."
		Preset.UNDERTALE: return "Black box, white border, pixel font, \"* \" prefix, red soul choices."
		Preset.DELTARUNE: return "Dark navy box with a double violet/periwinkle frame and a big portrait."
		Preset.SOFT: return "Pastel rounded box, friendly and gentle."
		Preset.VISUAL_NOVEL: return "Translucent bottom panel, sprites on a stage, centred choices."
		Preset.NOVEL: return "Full-screen page: lines pile up like a book."
		Preset.CLASSIC_RPG: return "Blue window with a double frame, name inside, pixel font."
		Preset.TERMINAL: return "Green-on-black computer terminal."
		Preset.PARCHMENT: return "Old paper with a brown double border."
		Preset.BUBBLE: return "Comic speech bubble that follows a character."
	return ""


static func preset_values(preset: int) -> Dictionary:
	match preset:
		Preset.CARTOON: return _preset_cartoon()
		Preset.UNDERTALE: return _preset_undertale()
		Preset.DELTARUNE: return _preset_deltarune()
		Preset.SOFT: return _preset_soft()
		Preset.VISUAL_NOVEL: return _preset_visual_novel()
		Preset.NOVEL: return _preset_novel()
		Preset.CLASSIC_RPG: return _preset_classic_rpg()
		Preset.TERMINAL: return _preset_terminal()
		Preset.PARCHMENT: return _preset_parchment()
		Preset.BUBBLE: return _preset_bubble()
	return {}


# One function per preset so each look can be read and edited on its own.
# Every key here must be a property of DialogueTheme: apply_preset() feeds them straight to set().
static func _preset_cartoon() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 220,
		"screen_margin": 36,
		"open_animation": OpenAnim.POP,
		"dim_amount": 0.0,
		"box_color": Color(0.996, 0.961, 0.9, 1),
		"border_color": Color(0.16, 0.26, 0.52, 1),
		"border_width": 5,
		"corner_radius": 30,
		"inner_border_color": Color(0.93, 0.8, 0.62, 1),
		"inner_border_width": 2,
		"inner_border_gap": 8,
		"hard_shadow": true,
		"shadow_offset": Vector2(0, 10),
		"shadow_color": Color(0.1, 0.18, 0.4, 0.32),
		"shadow_blur": 22,
		"bundled_font": BundledFont.GORDITAS,
		"pixel_perfect": false,
		"font_size": 34,
		"text_color": Color(1.0, 1.0, 1.0, 1.0),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 38.0,
		"pop_in_letters": true,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.FLOATING,
		"name_font_size": 28,
		"tilt_name_tag": true,
		"portrait_inside": true,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": false,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.HEART,
		"cursor_color": Color(0.93, 0.36, 0.4, 1),
		"cursor_outline_color": Color(0.16, 0.26, 0.52, 1),
		"choice_selected_color": Color(0.93, 0.36, 0.4, 1),
		"choice_layout": ChoiceLayout.FLOATING,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.93, 0.36, 0.4, 1),
		"bubble_width": 420,
	}


static func _preset_undertale() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 0.92,
		"box_height": 210,
		"screen_margin": 26,
		"open_animation": OpenAnim.NONE,
		"dim_amount": 0.0,
		"box_color": Color(0, 0, 0, 1),
		"border_color": Color(1, 1, 1, 1),
		"border_width": 6,
		"corner_radius": 0,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.PIXEL,
		"pixel_perfect": true,
		"font_size": 40,
		"text_color": Color(1, 1, 1, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 30.0,
		"pop_in_letters": false,
		"text_prefix": "* ",
		"padding": 0,
		"name_tag": NameTag.NONE,
		"name_font_size": 28,
		"tilt_name_tag": false,
		"portrait_inside": true,
		"portrait_size": 160,
		"portrait_frame": false,
		"portrait_nearest": true,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.HEART,
		"cursor_color": Color(1, 0, 0, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(1, 1, 0, 1),
		"choice_layout": ChoiceLayout.INSIDE_BOX,
		"continue_indicator": ContinueStyle.NONE,
		"arrow_color": Color(1, 1, 1, 1),
		"bubble_width": 420,
	}


static func _preset_deltarune() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 0.92,
		"box_height": 210,
		"screen_margin": 26,
		"open_animation": OpenAnim.NONE,
		"dim_amount": 0.0,
		"box_color": Color(0, 0, 0.05, 1),
		"border_color": Color(0.3, 0.2, 0.64, 1),
		"border_width": 4,
		"corner_radius": 0,
		"inner_border_color": Color(0.72, 0.8, 1, 1),
		"inner_border_width": 3,
		"inner_border_gap": 0,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.PIXEL,
		"pixel_perfect": true,
		"font_size": 40,
		"text_color": Color(1, 1, 1, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 34.0,
		"pop_in_letters": false,
		"text_prefix": "* ",
		"padding": 0,
		"name_tag": NameTag.NONE,
		"name_font_size": 28,
		"tilt_name_tag": false,
		"portrait_inside": true,
		"portrait_size": 170,
		"portrait_frame": false,
		"portrait_nearest": true,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.HEART,
		"cursor_color": Color(1, 0, 0, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(1, 1, 0.2, 1),
		"choice_layout": ChoiceLayout.INSIDE_BOX,
		"continue_indicator": ContinueStyle.NONE,
		"arrow_color": Color(0.72, 0.8, 1, 1),
		"bubble_width": 420,
	}


static func _preset_soft() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 220,
		"screen_margin": 36,
		"open_animation": OpenAnim.POP,
		"dim_amount": 0.0,
		"box_color": Color(1, 0.96, 0.98, 1),
		"border_color": Color(0.55, 0.4, 0.7, 1),
		"border_width": 4,
		"corner_radius": 36,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": true,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0.3, 0.1, 0.4, 0.25),
		"shadow_blur": 0,
		"bundled_font": BundledFont.GORDITAS,
		"pixel_perfect": false,
		"font_size": 34,
		"text_color": Color(0.3, 0.2, 0.4, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 38.0,
		"pop_in_letters": true,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.FLOATING,
		"name_font_size": 28,
		"tilt_name_tag": true,
		"portrait_inside": true,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": false,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.HEART,
		"cursor_color": Color(1, 0.4, 0.7, 1),
		"cursor_outline_color": Color(0.55, 0.4, 0.7, 1),
		"choice_selected_color": Color(0.85, 0.3, 0.6, 1),
		"choice_layout": ChoiceLayout.FLOATING,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(1, 0.4, 0.7, 1),
		"bubble_width": 420,
	}


static func _preset_visual_novel() -> Dictionary:
	return {
		"layout": Layout.VISUAL_NOVEL,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 200,
		"screen_margin": 28,
		"open_animation": OpenAnim.FADE,
		"dim_amount": 0.0,
		"box_color": Color(0.04, 0.05, 0.1, 0.86),
		"border_color": Color(1, 1, 1, 0.28),
		"border_width": 2,
		"corner_radius": 16,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.ENGINE_DEFAULT,
		"pixel_perfect": false,
		"font_size": 30,
		"text_color": Color(0.96, 0.97, 1, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 48.0,
		"pop_in_letters": false,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.FLOATING,
		"name_font_size": 26,
		"tilt_name_tag": false,
		"portrait_inside": false,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": true,
		"stage_height": 0.62,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.ARROW,
		"cursor_color": Color(0.55, 0.75, 1, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(0.7, 0.85, 1, 1),
		"choice_layout": ChoiceLayout.CENTERED,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.7, 0.85, 1, 1),
		"bubble_width": 420,
	}


static func _preset_novel() -> Dictionary:
	return {
		"layout": Layout.FULLSCREEN,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 220,
		"screen_margin": 48,
		"open_animation": OpenAnim.FADE,
		"dim_amount": 0.0,
		"box_color": Color(0.03, 0.03, 0.05, 0.93),
		"border_color": Color(0, 0, 0, 1),
		"border_width": 0,
		"corner_radius": 0,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.ENGINE_DEFAULT,
		"pixel_perfect": false,
		"font_size": 28,
		"text_color": Color(0.93, 0.92, 0.88, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 6,
		"text_speed": 55.0,
		"pop_in_letters": false,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.NONE,
		"name_font_size": 28,
		"tilt_name_tag": false,
		"portrait_inside": false,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": false,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.ARROW,
		"cursor_color": Color(0.9, 0.85, 0.7, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(1, 0.9, 0.6, 1),
		"choice_layout": ChoiceLayout.CENTERED,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.9, 0.85, 0.7, 1),
		"bubble_width": 420,
	}


static func _preset_classic_rpg() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 200,
		"screen_margin": 28,
		"open_animation": OpenAnim.SLIDE,
		"dim_amount": 0.0,
		"box_color": Color(0.04, 0.08, 0.4, 1),
		"border_color": Color(1, 1, 1, 1),
		"border_width": 4,
		"corner_radius": 8,
		"inner_border_color": Color(0.45, 0.55, 1, 1),
		"inner_border_width": 2,
		"inner_border_gap": 3,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.PIXEL,
		"pixel_perfect": true,
		"font_size": 30,
		"text_color": Color(1, 1, 1, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0.8),
		"text_shadow_offset": Vector2(3, 3),
		"line_spacing": 0,
		"text_speed": 40.0,
		"pop_in_letters": false,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.INSIDE,
		"name_font_size": 30,
		"tilt_name_tag": false,
		"portrait_inside": true,
		"portrait_size": 130,
		"portrait_frame": true,
		"portrait_nearest": true,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.ARROW,
		"cursor_color": Color(1, 1, 1, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(1, 1, 0.6, 1),
		"choice_layout": ChoiceLayout.FLOATING,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(1, 1, 1, 1),
		"bubble_width": 420,
	}


static func _preset_terminal() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 190,
		"screen_margin": 30,
		"open_animation": OpenAnim.FADE,
		"dim_amount": 0.0,
		"box_color": Color(0, 0.05, 0.01, 0.94),
		"border_color": Color(0.2, 0.95, 0.4, 1),
		"border_width": 2,
		"corner_radius": 0,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": false,
		"shadow_offset": Vector2(6, 9),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.PIXEL,
		"pixel_perfect": true,
		"font_size": 30,
		"text_color": Color(0.4, 1, 0.55, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0.35, 0.1, 0.8),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 70.0,
		"pop_in_letters": false,
		"text_prefix": "> ",
		"padding": 0,
		"name_tag": NameTag.INSIDE,
		"name_font_size": 30,
		"tilt_name_tag": false,
		"portrait_inside": true,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": true,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.ARROW,
		"cursor_color": Color(0.4, 1, 0.55, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(0.85, 1, 0.9, 1),
		"choice_layout": ChoiceLayout.INSIDE_BOX,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.4, 1, 0.55, 1),
		"bubble_width": 420,
	}


static func _preset_parchment() -> Dictionary:
	return {
		"layout": Layout.BOX,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 220,
		"screen_margin": 36,
		"open_animation": OpenAnim.POP,
		"dim_amount": 0.0,
		"box_color": Color(0.93, 0.85, 0.66, 1),
		"border_color": Color(0.33, 0.2, 0.1, 1),
		"border_width": 6,
		"corner_radius": 10,
		"inner_border_color": Color(0.5, 0.33, 0.16, 1),
		"inner_border_width": 2,
		"inner_border_gap": 4,
		"hard_shadow": true,
		"shadow_offset": Vector2(4, 6),
		"shadow_color": Color(0, 0, 0, 0.35),
		"shadow_blur": 0,
		"bundled_font": BundledFont.GORDITAS,
		"pixel_perfect": false,
		"font_size": 32,
		"text_color": Color(0.25, 0.14, 0.07, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 38.0,
		"pop_in_letters": true,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.FLOATING,
		"name_font_size": 26,
		"tilt_name_tag": true,
		"portrait_inside": true,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": false,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.HEART,
		"cursor_color": Color(0.5, 0.1, 0.05, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(0.6, 0.1, 0.05, 1),
		"choice_layout": ChoiceLayout.FLOATING,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.5, 0.1, 0.05, 1),
		"bubble_width": 420,
	}


static func _preset_bubble() -> Dictionary:
	return {
		"layout": Layout.BUBBLE,
		"box_position": BoxPosition.BOTTOM,
		"box_width": 1.0,
		"box_height": 220,
		"screen_margin": 36,
		"open_animation": OpenAnim.POP,
		"dim_amount": 0.0,
		"box_color": Color(1, 1, 1, 1),
		"border_color": Color(0.08, 0.08, 0.12, 1),
		"border_width": 4,
		"corner_radius": 24,
		"inner_border_color": Color(1, 1, 1, 0),
		"inner_border_width": 0,
		"inner_border_gap": 4,
		"hard_shadow": true,
		"shadow_offset": Vector2(3, 4),
		"shadow_color": Color(0, 0, 0, 0.25),
		"shadow_blur": 0,
		"bundled_font": BundledFont.GORDITAS,
		"pixel_perfect": false,
		"font_size": 26,
		"text_color": Color(0.1, 0.1, 0.14, 1),
		"text_outline_color": Color(0, 0, 0, 1),
		"text_outline_size": 0,
		"text_shadow_color": Color(0, 0, 0, 0),
		"text_shadow_offset": Vector2(2, 2),
		"line_spacing": 0,
		"text_speed": 45.0,
		"pop_in_letters": true,
		"text_prefix": "",
		"padding": 0,
		"name_tag": NameTag.INSIDE,
		"name_font_size": 22,
		"tilt_name_tag": false,
		"portrait_inside": false,
		"portrait_size": 150,
		"portrait_frame": false,
		"portrait_nearest": false,
		"stage_height": 0.8,
		"stage_dim_inactive": 0.45,
		"cursor": Cursor.ARROW,
		"cursor_color": Color(0.1, 0.1, 0.14, 1),
		"cursor_outline_color": Color(0, 0, 0, 0),
		"choice_selected_color": Color(0.8, 0.1, 0.2, 1),
		"choice_layout": ChoiceLayout.FLOATING,
		"continue_indicator": ContinueStyle.TRIANGLE,
		"arrow_color": Color(0.1, 0.1, 0.14, 1),
		"bubble_width": 440,
	}
