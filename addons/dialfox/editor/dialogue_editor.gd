@tool
extends VBoxContainer

const DocView := preload("dialogue_document_view.gd")
const Browser := preload("file_browser.gd")
const Preview := preload("dialogue_preview.gd")
const Style := preload("ds_style.gd")
const HomePage := preload("home_page.gd")
const CharacterPage := preload("character_page.gd")
const ThemePage := preload("theme_page.gd")
const SettingsPage := preload("settings_page.gd")
const DocsPage := preload("docs_page.gd")
const Templates := preload("templates.gd")
const NewDialogScene := preload("ui/new_dialogue_dialog.tscn")
const ProblemScene := preload("ui/problem_dialog.tscn")
const ToastScene := preload("ui/toast.tscn")
const GotoScene := preload("ui/goto_line_dialog.tscn")
const CloseConfirmScene := preload("ui/close_confirm_dialog.tscn")

const PAGE_TITLES := {"home": "Home", "dialogues": "Dialogues", "characters": "Characters", "themes": "Themes", "settings": "Settings", "docs": "Docs"}
const PAGE_COLORS := {"home": "coral", "dialogues": "blue", "characters": "green", "themes": "orange", "settings": "teal", "docs": "yellow"}
const PAGE_ICONS := {"home": "Node", "dialogues": "TextFile", "characters": "Skeleton2D", "themes": "Theme", "settings": "Tools", "docs": "Help"}
const PAGE_KEYS: Array[String] = ["home", "dialogues", "characters", "themes", "settings", "docs"]

enum Menu {
	NEW, OPEN, SAVE, SAVE_AS, SAVE_ALL, CLOSE, RELOAD,
	UNDO, REDO, FIND, REPLACE, GOTO, COMMENT,
	PLAY, STOP, NEXT, SKIP,
	VALIDATE, RESCAN, HELP, TOGGLE_MODE,
	INSERT_BASE = 1000,
}

const NEW_TEMPLATE := """# New dialogue.  "Name (mood): text"  - lines starting with # are comments.
Hero (happy): Hello, world! {wait 0.4}I'm [bounce]bouncy[/bounce].
"""

const SNIPPETS := [
	{"header": "Structure"},
	{"label": "Speaker line", "block": "Name (happy): Text goes here."},
	{"label": "Choice block", "block": "\n? What do you say?\n- First option => first_label\n- Second option => second_label"},
	{"label": "Choice option with condition", "block": "- Secret option => secret_label @if my_var >= 1"},
	{"label": "Label", "block": "\n~ label_name"},
	{"label": "Jump  => label", "block": "=> label_name"},
	{"label": "Jump to end", "block": "=> end"},
	{"header": "Logic"},
	{"label": "@set  name = value", "block": "@set my_var = 1"},
	{"label": "@set  name += 1", "block": "@set my_var += 1"},
	{"label": "@calc  name = expression", "block": "@calc my_var = my_var * 2 + 1"},
	{"label": "@if  condition => label", "block": "@if my_var >= 1 => label_name"},
	{"label": "@if  a and not b => label", "block": "@if has_key and not angry => label_name"},
	{"label": "@random  labels", "block": "@random label_a label_b"},
	{"label": "@end", "block": "@end"},
	{"header": "Events & effects"},
	{"label": "@event  name args", "block": "@event event_name arg"},
	{"label": "@wait  seconds", "block": "@wait 1.0"},
	{"label": "@shake", "block": "@shake 10 0.5"},
	{"label": "@flash", "block": "@flash"},
	{"label": "@fade / @unfade", "block": "@fade black 1.0\n@unfade 1.0"},
	{"label": "@bg  name", "block": "@bg background_name 0.8"},
	{"label": "@music  name", "block": "@music music_name"},
	{"label": "@sfx  name", "block": "@sfx sound_name"},
	{"label": "@theme  name", "block": "@theme undertale"},
	{"header": "Stage"},
	{"label": "@show  character", "block": "@show Name left happy"},
	{"label": "@hide  character", "block": "@hide Name"},
	{"label": "@speaker  Name", "block": "@speaker Name"},
	{"label": "@clear  (novel page)", "block": "@clear"},
	{"header": "Inline commands"},
	{"label": "{$variable}", "inline": "{$my_var}"},
	{"label": "{=expression}", "inline": "{=my_var * 2}"},
	{"label": "{wait 0.5}", "inline": "{wait 0.5}"},
	{"label": "{pause}", "inline": "{pause}"},
	{"label": "{speed 0.5} ... {speed}", "inline": "{speed 0.5}"},
	{"label": "{silent} ... {/silent}", "open": "{silent}", "close": "{/silent}"},
	{"label": "{mood happy}", "inline": "{mood happy}"},
	{"label": "{shake 6}", "inline": "{shake 6}"},
	{"label": "{flash}", "inline": "{flash}"},
	{"label": "{sfx name}", "inline": "{sfx name}"},
	{"label": "{pitch 1.5}", "inline": "{pitch 1.5}"},
	{"label": "{auto 2}", "inline": "{auto 2}"},
	{"label": "{event name arg}", "inline": "{event name arg}"},
	{"header": "Text effects"},
	{"label": "[bounce]", "open": "[bounce]", "close": "[/bounce]"},
	{"label": "[shiver]", "open": "[shiver]", "close": "[/shiver]"},
	{"label": "[jelly]", "open": "[jelly]", "close": "[/jelly]"},
	{"label": "[swing]", "open": "[swing]", "close": "[/swing]"},
	{"label": "[glitch]", "open": "[glitch]", "close": "[/glitch]"},
	{"label": "[flicker]", "open": "[flicker]", "close": "[/flicker]"},
	{"label": "[pop]", "open": "[pop]", "close": "[/pop]"},
	{"label": "[wave]", "open": "[wave]", "close": "[/wave]"},
	{"label": "[shake]", "open": "[shake]", "close": "[/shake]"},
	{"label": "[tornado]", "open": "[tornado]", "close": "[/tornado]"},
	{"label": "[rainbow]", "open": "[rainbow]", "close": "[/rainbow]"},
	{"label": "[fade]", "open": "[fade]", "close": "[/fade]"},
	{"label": "[pulse]", "open": "[pulse]", "close": "[/pulse]"},
	{"label": "[color=red]", "open": "[color=red]", "close": "[/color]"},
	{"label": "[b] [i] [u] [s]", "open": "[b]", "close": "[/b]"},
]

var _page_holder: VBoxContainer
var _pages: Dictionary = {}
var _page_bar: TabBar
var _accent_strip: ColorRect
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: Timer
var _new_dialog: ConfirmationDialog
var _template_list: ItemList
var _template_preview: TextEdit
var _template_desc: Label
var _problem_dialog: AcceptDialog
var _problem_label: Label
var _no_problems: Control
var _vars_tree: Tree
var _current_page: String = "home"

var _home: HomePage
var _char_page: CharacterPage
var _theme_page: ThemePage
var _settings_page: SettingsPage

var _tabs: TabContainer
var _empty_state: Control
var _browser: Browser
var _preview: Preview
var _problems: Tree
var _output: RichTextLabel
var _bottom_tabs: TabContainer
var _vars_edit: TextEdit
var _status: Label
var _file_label: Label
var _save_button: Button

var _open_dialog: EditorFileDialog
var _save_dialog: EditorFileDialog
var _close_confirm: ConfirmationDialog
var _goto_dialog: ConfirmationDialog
var _goto_spin: SpinBox

var _save_target: DocView
var _after_save: Callable
var _pending_close: DocView

var _speakers: Dictionary = {}
var _speaker_paths: Dictionary = {}
var _relint_timer: Timer


func _ready() -> void:
	name = "DialogueEditor"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	_build_header()

	_page_holder = VBoxContainer.new()
	_page_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_page_holder)

	_home = HomePage.new()
	_home.action.connect(_on_home_action)
	_add_page("home", _home)
	_add_page("dialogues", _build_dialogues_page())
	_char_page = CharacterPage.new()
	_add_page("characters", _char_page)
	_theme_page = ThemePage.new()
	_add_page("themes", _theme_page)
	_settings_page = SettingsPage.new()
	_add_page("settings", _settings_page)
	_add_page("docs", DocsPage.new())

	_build_dialogs()

	_relint_timer = Timer.new()
	_relint_timer.one_shot = true
	_relint_timer.wait_time = 0.3
	_relint_timer.timeout.connect(_relint_all)
	add_child(_relint_timer)

	_char_page.resources_refreshed.connect(_on_speakers_refreshed)
	_char_page.resource_edited.connect(_on_speaker_edited)
	_char_page.log_message.connect(_log)
	_theme_page.resources_refreshed.connect(_on_themes_refreshed)
	_theme_page.resource_edited.connect(func(_r: Resource): _preview.touch())
	_theme_page.log_message.connect(_log)
	_settings_page.log_message.connect(_log)
	_preview.play_requested.connect(_play)
	_preview.log_message.connect(_log)
	_preview.finished.connect(_on_preview_finished)
	_browser.file_activated.connect(open_path)
	_browser.new_requested.connect(new_document)
	_browser.outline_activated.connect(func(line: int):
		var v := _current()
		if v != null:
			v.goto_line(line))

	_update_empty_state()
	_on_speakers_refreshed()
	_on_themes_refreshed()
	_home.set_recent(_recent())
	_home.set_first_run(_recent().is_empty())
	_preview.variables_changed.connect(_show_variables)
	_show_page("home")


func _build_header() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	_page_bar = TabBar.new()
	_page_bar.tab_alignment = TabBar.ALIGNMENT_LEFT
	_page_bar.clip_tabs = false
	for key in PAGE_KEYS:
		_page_bar.add_tab(PAGE_TITLES[key], Style.icon(PAGE_ICONS[key]))
	_page_bar.tab_changed.connect(func(i: int): _apply_page(PAGE_KEYS[i]))
	bar.add_child(_page_bar)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.modulate = Color(1, 1, 1, 0.6)
	bar.add_child(_status)
	_accent_strip = ColorRect.new()
	_accent_strip.custom_minimum_size.y = 3.0 * Style.scale()
	add_child(_accent_strip)


func _add_page(key: String, page: Control) -> void:
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.visible = false
	_page_holder.add_child(page)
	_pages[key] = page


func _show_page(key: String) -> void:
	var i: int = PAGE_KEYS.find(key)
	if i < 0:
		return
	if _page_bar.current_tab != i:
		_page_bar.current_tab = i
	else:
		_apply_page(key)


func _apply_page(key: String) -> void:
	_current_page = key
	var tint := Style.pop(String(PAGE_COLORS.get(key, "blue")))
	_page_bar.add_theme_color_override("font_selected_color", tint)
	if _accent_strip != null:
		_accent_strip.color = tint
	for k in _pages:
		(_pages[k] as Control).visible = k == key
	if key == "home":
		_home.set_recent(_recent())
		_home.set_first_run(_recent().is_empty())


func _build_dialogues_page() -> Control:
	var main := HSplitContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_browser = Browser.new()
	main.add_child(_browser)

	var rest := HSplitContainer.new()
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(rest)

	var center := VSplitContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.add_child(center)
	center.add_child(_build_documents_area())
	center.add_child(_build_bottom_panel())

	_preview = Preview.new()
	_preview.custom_minimum_size.x = 400
	rest.add_child(_preview)
	return main


func _menu_button(title: String, items: Array) -> MenuButton:
	var mb := MenuButton.new()
	mb.text = title
	mb.flat = true
	var popup := mb.get_popup()
	for it in items:
		if it[0] == -1:
			popup.add_separator()
		elif it.size() > 2:
			popup.add_item(it[1], it[0], it[2])
		else:
			popup.add_item(it[1], it[0])
	popup.id_pressed.connect(_on_menu)
	return mb


func _build_toolbar() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.dark3(), 6, Color(0, 0, 0, 0), 0, 4))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	panel.add_child(bar)
	bar.add_child(_menu_button("File", [
		[Menu.NEW, "New .dlg", KEY_MASK_CMD_OR_CTRL | KEY_N],
		[Menu.OPEN, "Open...", KEY_MASK_CMD_OR_CTRL | KEY_O],
		[-1],
		[Menu.SAVE, "Save", KEY_MASK_CMD_OR_CTRL | KEY_S],
		[Menu.SAVE_AS, "Save As...", KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT | KEY_S],
		[Menu.SAVE_ALL, "Save All"],
		[-1],
		[Menu.RELOAD, "Reload from disk"],
		[Menu.CLOSE, "Close tab", KEY_MASK_CMD_OR_CTRL | KEY_W],
	]))
	bar.add_child(_menu_button("Edit", [
		[Menu.UNDO, "Undo", KEY_MASK_CMD_OR_CTRL | KEY_Z],
		[Menu.REDO, "Redo", KEY_MASK_CMD_OR_CTRL | KEY_Y],
		[-1],
		[Menu.FIND, "Find...", KEY_MASK_CMD_OR_CTRL | KEY_F],
		[Menu.REPLACE, "Replace...", KEY_MASK_CMD_OR_CTRL | KEY_H],
		[Menu.GOTO, "Go to line...", KEY_MASK_CMD_OR_CTRL | KEY_G],
		[Menu.COMMENT, "Toggle comment", KEY_MASK_CMD_OR_CTRL | KEY_SLASH],
		[-1],
		[Menu.TOGGLE_MODE, "Switch Text / Graph", KEY_MASK_CMD_OR_CTRL | KEY_E],
	]))
	var insert := MenuButton.new()
	insert.text = "Insert"
	insert.flat = true
	var popup := insert.get_popup()
	for i in SNIPPETS.size():
		var s: Dictionary = SNIPPETS[i]
		if s.has("header"):
			popup.add_separator(String(s["header"]))
		else:
			popup.add_item(String(s["label"]), Menu.INSERT_BASE + i)
	popup.id_pressed.connect(_on_menu)
	bar.add_child(insert)
	bar.add_child(_menu_button("Tools", [
		[Menu.VALIDATE, "Validate current script"],
		[Menu.RESCAN, "Rescan project"],
		[-1],
		[Menu.HELP, "Syntax guide"],
	]))
	bar.add_child(VSeparator.new())
	_save_button = Style.button("Save", "Save", "Ctrl+S")
	_save_button.flat = true
	_save_button.pressed.connect(save_current)
	bar.add_child(_save_button)
	var play := Style.button("Play", "Play", "Play / restart in the preview (F5)")
	play.flat = true
	play.pressed.connect(func(): _play(_preview.get_start_label()))
	bar.add_child(play)
	var stop := Style.button("Stop", "Stop")
	stop.flat = true
	stop.pressed.connect(func(): _preview.stop())
	bar.add_child(stop)
	_file_label = Label.new()
	_file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_file_label.modulate = Color(1, 1, 1, 0.55)
	_file_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(_file_label)
	return panel


func _build_documents_area() -> Control:
	var holder := VBoxContainer.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size.y = 220
	holder.add_child(_build_toolbar())
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.drag_to_rearrange_enabled = true
	holder.add_child(_tabs)
	var bar := _tabs.get_tab_bar()
	bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ACTIVE_ONLY
	bar.tab_close_pressed.connect(func(idx: int): _request_close(_tabs.get_tab_control(idx) as DocView))
	_tabs.tab_changed.connect(_on_tab_changed)

	var empty := CenterContainer.new()
	empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ev: VBoxContainer = Style.empty_state("thinking", "No dialogue open",
		"Pick one from the list on the left, or start a new one from a template.", 80)
	empty.add_child(ev)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ev.add_child(btns)
	var nb := Style.button("New dialogue", "Add")
	nb.pressed.connect(new_document)
	btns.add_child(nb)
	var ob := Style.button("Open...", "Load")
	ob.pressed.connect(func(): _open_dialog.popup_centered_ratio(0.6))
	btns.add_child(ob)
	_empty_state = empty
	holder.add_child(empty)
	return holder


func _build_bottom_panel() -> Control:
	_bottom_tabs = TabContainer.new()
	_bottom_tabs.custom_minimum_size.y = 150 * Style.scale()

	var problems_box := VBoxContainer.new()
	problems_box.name = "Problems"
	_bottom_tabs.add_child(problems_box)
	_problems = Tree.new()
	_problems.columns = 3
	_problems.column_titles_visible = true
	_problems.set_column_title(0, "")
	_problems.set_column_title(1, "Where")
	_problems.set_column_title(2, "Message")
	_problems.set_column_expand(0, false)
	_problems.set_column_custom_minimum_width(0, 28)
	_problems.set_column_expand(1, false)
	_problems.set_column_custom_minimum_width(1, 64)
	_problems.hide_root = true
	_problems.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_problems.item_selected.connect(_on_problem_activated)
	_problems.item_activated.connect(_on_problem_activated)
	problems_box.add_child(_problems)
	var ok_center := CenterContainer.new()
	ok_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ok_box := HBoxContainer.new()
	ok_box.add_theme_constant_override("separation", 10)
	ok_center.add_child(ok_box)
	var happy: TextureRect = Style.mascot("happy", 48)
	if happy != null:
		ok_box.add_child(happy)
	ok_box.add_child(Style.label("No problems found."))
	problems_box.add_child(ok_center)
	_no_problems = ok_center

	_output = RichTextLabel.new()
	_output.name = "Output"
	_output.bbcode_enabled = true
	_output.scroll_following = true
	_output.selection_enabled = true
	_bottom_tabs.add_child(_output)

	var vars := HSplitContainer.new()
	vars.name = "Variables"
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(Style.label("Test variables (set before playing)", 0, Style.dim_text()))
	_vars_edit = TextEdit.new()
	_vars_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vars_edit.placeholder_text = "one per line:\nplayer_name = Fenn\ngold = 100\nexamples_seen = 1"
	_vars_edit.text_changed.connect(func(): _relint_timer.start())
	left.add_child(_vars_edit)
	vars.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(Style.label("Live values while the preview plays", 0, Style.dim_text()))
	_vars_tree = Tree.new()
	_vars_tree.columns = 2
	_vars_tree.column_titles_visible = true
	_vars_tree.set_column_title(0, "Variable")
	_vars_tree.set_column_title(1, "Value")
	_vars_tree.hide_root = true
	_vars_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_vars_tree)
	vars.add_child(right)
	_bottom_tabs.add_child(vars)
	return _bottom_tabs


func _build_dialogs() -> void:
	_open_dialog = _file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILE, "Open dialogue")
	_open_dialog.file_selected.connect(open_path)
	_save_dialog = _file_dialog(EditorFileDialog.FILE_MODE_SAVE_FILE, "Save dialogue")
	_save_dialog.file_selected.connect(_on_save_path_chosen)

	_close_confirm = CloseConfirmScene.instantiate()
	_close_confirm.add_button("Discard", true, "discard")
	_close_confirm.confirmed.connect(_on_close_save)
	_close_confirm.custom_action.connect(_on_close_custom)
	add_child(_close_confirm)

	_new_dialog = NewDialogScene.instantiate()
	_template_list = _new_dialog.get_node("%TemplateList")
	_template_desc = _new_dialog.get_node("%Description")
	_template_preview = _new_dialog.get_node("%Preview")
	_template_list.custom_minimum_size *= Style.scale()
	_template_desc.add_theme_color_override("font_color", Style.dim_text())
	for t in Templates.LIST:
		_template_list.add_item("%s  (%s)" % [t["title"], t["genre"]])
	_template_list.item_selected.connect(_on_template_selected)
	_template_list.item_activated.connect(func(_i: int): _new_dialog.hide(); _on_template_confirmed())
	_new_dialog.confirmed.connect(_on_template_confirmed)
	_new_dialog.about_to_popup.connect(func():
		_template_list.select(0)
		_on_template_selected(0))
	add_child(_new_dialog)

	_problem_dialog = ProblemScene.instantiate()
	_problem_label = _problem_dialog.get_node("%Message")
	_problem_label.custom_minimum_size.x *= Style.scale()
	var oops: Control = _problem_dialog.get_node("Row/Mascot")
	oops.custom_minimum_size *= Style.scale()
	add_child(_problem_dialog)

	_toast_panel = ToastScene.instantiate()
	_toast_label = _toast_panel.get_node("%Message")
	var happy: Control = _toast_panel.get_node("Row/Mascot")
	happy.custom_minimum_size *= Style.scale()
	add_child(_toast_panel)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.wait_time = 1.8
	_toast_timer.timeout.connect(func(): _toast_panel.hide())
	add_child(_toast_timer)

	_goto_dialog = GotoScene.instantiate()
	_goto_spin = _goto_dialog.get_node("%Line")
	_goto_dialog.confirmed.connect(_on_goto_confirmed)
	add_child(_goto_dialog)


func _on_goto_confirmed() -> void:
	var v := _current()
	if v != null:
		v.goto_line(int(_goto_spin.value) - 1)


func _file_dialog(mode: int, title: String) -> EditorFileDialog:
	var d := EditorFileDialog.new()
	d.access = EditorFileDialog.ACCESS_RESOURCES
	d.file_mode = mode as EditorFileDialog.FileMode
	d.title = title
	d.add_filter("*.dlg", "Dialogue script")
	d.add_filter("*.tres", "DialogueScript resource")
	add_child(d)
	return d


func _on_home_action(act: String, arg: String) -> void:
	match act:
		"new_dialogue":
			_show_page("dialogues")
			new_document()
		"new_character":
			_show_page("characters")
			_char_page._request_new()
		"new_theme":
			_show_page("themes")
			_theme_page._request_new()
		"open_file":
			_show_page("dialogues")
			open_path(arg)
		"goto":
			_show_page(arg)


func _recent() -> Array:
	var es := EditorInterface.get_editor_settings()
	var arr: Array = es.get_project_metadata("dialfox", "recent", [])
	return arr.filter(func(p) -> bool: return FileAccess.file_exists(String(p)))


func _remember(path: String) -> void:
	if path == "":
		return
	var arr := _recent()
	arr.erase(path)
	arr.push_front(path)
	if arr.size() > 8:
		arr.resize(8)
	EditorInterface.get_editor_settings().set_project_metadata("dialfox", "recent", arr)


func _current() -> DocView:
	return _tabs.get_current_tab_control() as DocView if _tabs.get_tab_count() > 0 else null


func _views() -> Array[DocView]:
	var out: Array[DocView] = []
	for i in _tabs.get_tab_count():
		out.append(_tabs.get_tab_control(i) as DocView)
	return out


func new_document() -> void:
	_show_page("dialogues")
	_new_dialog.popup_centered(Vector2i(int(760 * Style.scale()), int(480 * Style.scale())))


func _template_text(entry: Dictionary) -> String:
	if entry.has("text"):
		return String(entry["text"])
	var path: String = DialogueSettings.addon_dir().path_join("examples").path_join(String(entry.get("file", "")))
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _on_template_selected(i: int) -> void:
	var entry: Dictionary = Templates.LIST[i]
	_template_desc.text = String(entry["desc"])
	_template_preview.text = _template_text(entry)


func _on_template_confirmed() -> void:
	var sel: PackedInt32Array = _template_list.get_selected_items()
	var i: int = sel[0] if not sel.is_empty() else 0
	_add_view(_template_text(Templates.LIST[i]), "", DocView.Kind.FILE, null)


func open_path(path: String) -> void:
	_show_page("dialogues")
	for v in _views():
		if v.path == path:
			_tabs.current_tab = _tabs.get_tab_idx_from_control(v)
			return
	if path.ends_with(".tres") or path.ends_with(".res"):
		var res := load(path)
		if not res is DialogueScript:
			_log("%s is not a DialogueScript resource." % path, "error")
			return
		_add_view((res as DialogueScript).text, path, DocView.Kind.RESOURCE, res)
	else:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			_log("Could not open %s (error %d)." % [path, FileAccess.get_open_error()], "error")
			return
		_add_view(f.get_as_text(), path, DocView.Kind.FILE, null)
	_remember(path)


func _add_view(text: String, path: String, kind: DocView.Kind, res: DialogueScript) -> void:
	var v := DocView.new()
	v.context_provider = _lint_context
	_tabs.add_child(v)
	v.setup(text, path, kind, res)
	v.changed.connect(_on_view_changed)
	v.linted.connect(_on_view_linted)
	v.action_requested.connect(_on_view_action)
	v.problem.connect(_show_problem_dialog)
	v.mode_changed.connect(func(_v: Control): _on_tab_changed(_tabs.current_tab))
	_tabs.current_tab = _tabs.get_tab_count() - 1
	_update_tab_title(v)
	_update_empty_state()
	_on_tab_changed(_tabs.current_tab)
	v.code.grab_focus()


func _update_empty_state() -> void:
	var has_docs := _tabs.get_tab_count() > 0
	_tabs.visible = has_docs
	_empty_state.visible = not has_docs


func _update_tab_title(v: DocView) -> void:
	var idx := _tabs.get_tab_idx_from_control(v)
	if idx >= 0:
		_tabs.set_tab_title(idx, v.display_name() + (" (*)" if v.is_dirty() else ""))
		_tabs.set_tab_tooltip(idx, v.path)


func _on_view_changed(v: Control) -> void:
	_update_tab_title(v as DocView)
	if v == _current():
		_file_label.text = (v as DocView).path


func _on_tab_changed(_idx: int) -> void:
	var v := _current()
	if v == null:
		_problems.clear()
		_preview.set_labels([])
		_browser.set_outline([])
		_browser.set_current("")
		_file_label.text = ""
		return
	_file_label.text = v.path if v.path != "" else "(unsaved)"
	_browser.set_current(v.path)
	_show_problems(v)
	_preview.set_labels(v.get_labels())
	_browser.set_outline(v.last_result.get("nodes", []))


func _on_view_linted(v: Control, _result: Dictionary) -> void:
	if v == _current():
		_show_problems(v as DocView)
		_preview.set_labels((v as DocView).get_labels())
		_browser.set_outline((v as DocView).last_result.get("nodes", []))


func _on_view_action(action: String) -> void:
	match action:
		"save": save_current()
		"save_as": _save_as(_current())
		"find": _current().show_find(false)
		"replace": _current().show_find(true)
		"goto": _on_menu(Menu.GOTO)
		"play": _play(_preview.get_start_label())


func save_current() -> void:
	match _current_page:
		"characters": _char_page.save()
		"themes": _theme_page.save()
		"settings": _settings_page._save()
		_:
			var v := _current()
			if v != null:
				_save_view(v)


func save_all() -> void:
	for v in _views():
		if v.is_dirty() and v.path != "":
			_save_view(v)
	if _char_page != null:
		_char_page.save_if_dirty()
	if _theme_page != null:
		_theme_page.save_if_dirty()


func shutdown() -> void:
	save_all()
	if _preview != null:
		_preview.stop()


func _save_view(v: DocView) -> bool:
	if v.path == "":
		_save_as(v)
		return false
	var err := v.save()
	if err != OK:
		_log("Could not save %s (error %d)." % [v.path, err], "error")
		return false
	_log("Saved %s" % v.path, "info")
	_toast("Saved")
	return true


func _save_as(v: DocView) -> void:
	if v == null:
		return
	_save_target = v
	var start := v.path
	if start == "":
		var folder := String(DialogueSettings.get_value(DialogueSettings.KEY_NEW_FILE_FOLDER))
		if not DirAccess.dir_exists_absolute(folder):
			DirAccess.make_dir_recursive_absolute(folder)
		start = folder.path_join("untitled.dlg")
	_save_dialog.current_path = start
	_save_dialog.popup_centered_ratio(0.6)


func _on_save_path_chosen(path: String) -> void:
	if _save_target == null or not is_instance_valid(_save_target):
		return
	if path.get_extension() == "":
		path += ".dlg"
	var existed := FileAccess.file_exists(path)
	var err := _save_target.write_to(path)
	if err != OK:
		_log("Could not save %s (error %d)." % [path, err], "error")
		_after_save = Callable()
		return
	_log("Saved %s" % path, "info")
	_remember(path)
	if not existed:
		EditorInterface.get_resource_filesystem().scan()
		_browser.refresh()
	_browser.set_current(path)
	if _after_save.is_valid():
		var cb := _after_save
		_after_save = Callable()
		cb.call()


func _request_close(v: DocView) -> void:
	if v == null:
		return
	if not v.is_dirty():
		_close_view(v)
		return
	_pending_close = v
	_close_confirm.title = "Unsaved changes"
	_close_confirm.dialog_text = "Save changes to %s before closing?" % v.display_name()
	_close_confirm.popup_centered()


func _on_close_save() -> void:
	var v := _pending_close
	if v == null or not is_instance_valid(v):
		return
	if v.path == "":
		_after_save = _close_view.bind(v)
		_save_as(v)
	elif _save_view(v):
		_close_view(v)


func _on_close_custom(action: StringName) -> void:
	if action == &"discard" and _pending_close != null and is_instance_valid(_pending_close):
		_close_confirm.hide()
		_close_view(_pending_close)


func _close_view(v: DocView) -> void:
	if v == null or not is_instance_valid(v):
		return
	_tabs.remove_child(v)
	v.queue_free()
	if _pending_close == v:
		_pending_close = null
	_update_empty_state()
	_on_tab_changed(_tabs.current_tab)


func _on_menu(id: int) -> void:
	var v := _current()
	if id >= Menu.INSERT_BASE:
		_insert(SNIPPETS[id - Menu.INSERT_BASE])
		return
	match id:
		Menu.NEW: new_document()
		Menu.OPEN: _open_dialog.popup_centered_ratio(0.6)
		Menu.SAVE: save_current()
		Menu.SAVE_AS: _save_as(v)
		Menu.SAVE_ALL: save_all()
		Menu.CLOSE: _request_close(v)
		Menu.RELOAD: _reload_current()
		Menu.UNDO:
			if v:
				v.undo()
		Menu.REDO:
			if v:
				v.redo()
		Menu.TOGGLE_MODE:
			if v:
				v.set_mode(DocView.Mode.TEXT if v.mode == DocView.Mode.GRAPH else DocView.Mode.GRAPH)
		Menu.FIND:
			if v and v.mode == DocView.Mode.TEXT:
				v.show_find(false)
		Menu.REPLACE:
			if v and v.mode == DocView.Mode.TEXT:
				v.show_find(true)
		Menu.GOTO:
			if v:
				_goto_spin.max_value = v.code.get_line_count()
				_goto_spin.value = v.code.get_caret_line() + 1
				_goto_dialog.popup_centered()
		Menu.COMMENT:
			if v and v.mode == DocView.Mode.TEXT:
				v.code.toggle_comment()
		Menu.PLAY: _play(_preview.get_start_label())
		Menu.NEXT: _preview.advance()
		Menu.SKIP: _preview.skip_typing()
		Menu.STOP: _preview.stop()
		Menu.VALIDATE:
			if v:
				v.lint_now()
				var n: int = (v.last_result["diagnostics"] as Array).size()
				_log("%s: %d problem(s)." % [v.display_name(), n], "info")
				_bottom_tabs.current_tab = 0
		Menu.RESCAN:
			EditorInterface.get_resource_filesystem().scan()
			_browser.refresh()
		Menu.HELP: _show_page("docs")


func _insert(s: Dictionary) -> void:
	var v := _current()
	if v == null:
		return
	if s.has("block"):
		v.code.insert_block(String(s["block"]))
	elif s.has("inline"):
		v.code.insert_text_at_caret(String(s["inline"]))
		v.code.grab_focus()
	elif s.has("open"):
		v.code.wrap_or_insert(String(s["open"]), String(s["close"]))


func _reload_current() -> void:
	var v := _current()
	if v == null or v.path == "":
		return
	var path := v.path
	_close_view(v)
	if path.ends_with(".tres"):
		ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	open_path(path)


func _play(start_label: String) -> void:
	var v := _current()
	if v == null:
		_log("Open a dialogue script first.", "warning")
		return
	var errors := 0
	for d in v.last_result.get("diagnostics", []):
		if d["severity"] == "error":
			errors += 1
	if errors > 0:
		_log("%s has %d error(s): playing anyway, but those lines may not behave." % [v.display_name(), errors], "warning")
	_preview.set_variables(_parse_test_variables())
	_preview.set_labels(v.get_labels())
	if v.kind == DocView.Kind.RESOURCE and v.resource != null:
		_preview.play_script_text(v.resource, v.get_text(), start_label)
	else:
		_preview.play(v.get_text(), start_label)


func _parse_test_variables() -> Dictionary:
	var vars := {}
	for raw in _vars_edit.text.split("\n"):
		var line := String(raw).strip_edges()
		if line == "" or line.begins_with("#") or not line.contains("="):
			continue
		var key := line.get_slice("=", 0).strip_edges()
		if key != "":
			vars[key] = DialogueParser.to_value(line.substr(line.find("=") + 1).strip_edges())
	return vars


func _on_preview_finished(variables: Dictionary) -> void:
	_show_variables(variables)


func _show_variables(variables: Dictionary) -> void:
	_vars_tree.clear()
	var root := _vars_tree.create_item()
	var keys: Array = variables.keys()
	keys.sort()
	for k in keys:
		var item := _vars_tree.create_item(root)
		item.set_text(0, str(k))
		item.set_text(1, str(variables[k]))


func _show_problems(v: DocView) -> void:
	_problems.clear()
	var root := _problems.create_item()
	var diags: Array = v.last_result.get("diagnostics", [])
	for d in diags:
		var item := _problems.create_item(root)
		var icon_name := "StatusError"
		if d["severity"] == "warning":
			icon_name = "StatusWarning"
		elif d["severity"] == "info":
			icon_name = "NodeInfo"
		var ic: Texture2D = Style.icon(icon_name)
		if ic != null:
			item.set_icon(0, ic)
		var line: int = int(d.get("line", -1))
		item.set_text(1, ("line %d" % (line + 1)) if line >= 0 else "node")
		item.set_text(2, String(d["message"]))
		item.set_metadata(0, {"line": line, "node": int(d.get("node", -1))})
	_problems.visible = not diags.is_empty()
	_no_problems.visible = diags.is_empty()
	_bottom_tabs.set_tab_title(0, "Problems (%d)" % diags.size() if not diags.is_empty() else "Problems")
	_bottom_tabs.set_tab_title(1, "Output")
	_bottom_tabs.set_tab_title(2, "Variables")


func _on_problem_activated() -> void:
	var item := _problems.get_selected()
	var v := _current()
	if item == null or v == null or not item.get_metadata(0) is Dictionary:
		return
	v.goto_problem(item.get_metadata(0))


func _toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.reset_size()
	_toast_panel.show()
	_toast_panel.global_position = global_position + size - _toast_panel.size - Vector2(20, 20) * Style.scale()
	_toast_timer.start()


func _show_problem_dialog(message: String) -> void:
	_problem_label.text = message
	_problem_dialog.popup_centered()
	_log(message, "error")


func _log(text: String, severity: String = "info") -> void:
	var color := "#b0b8c0"
	match severity:
		"error": color = "#ff6b6b"
		"warning": color = "#ffd166"
		"line": color = "#e8e8e8"
	_output.append_text("[color=%s]%s[/color]\n" % [color, text.replace("[", "[lb]")])
	_status.text = text.left(90)


func _lint_context() -> Dictionary:
	var theme_names: Array = []
	for i in DialogueTheme.Preset.keys().size():
		theme_names.append(String(DialogueTheme.Preset.keys()[i]).to_lower())
	if _theme_page != null:
		for p in _theme_page.paths:
			var n := String(p).get_file().get_basename().to_lower()
			if not theme_names.has(n):
				theme_names.append(n)
	return {
		"speakers": _speakers,
		"speaker_paths": _speaker_paths,
		"speaker_folders": DialogueSettings.get_speaker_folders(),
		"voice_folder": DialogueSettings.get_value(DialogueSettings.KEY_VOICE_FOLDER),
		"sfx_folder": DialogueSettings.get_value(DialogueSettings.KEY_SFX_FOLDER),
		"music_folder": DialogueSettings.get_value(DialogueSettings.KEY_MUSIC_FOLDER),
		"background_folder": DialogueSettings.get_value(DialogueSettings.KEY_BACKGROUND_FOLDER),
		"theme_names": theme_names,
		"known_vars": _parse_test_variables().keys(),
	}


func _on_speakers_refreshed() -> void:
	_speakers.clear()
	_speaker_paths.clear()
	for p in _char_page.paths:
		var res := load(p)
		if res is DialogueSpeaker:
			var s: DialogueSpeaker = res
			_speakers[s.get_key()] = s
			_speaker_paths[s.get_key()] = p
	_preview.refresh_speakers(_speakers)
	_relint_timer.start()


func _on_themes_refreshed() -> void:
	_preview.refresh_project_themes(_theme_page.paths)
	_relint_timer.start()


func _on_speaker_edited(_res: Resource) -> void:
	_on_speakers_refreshed()
	_preview.touch()


func _relint_all() -> void:
	for v in _views():
		v.lint_now()
