@tool
extends ScrollContainer

const Style := preload("ds_style.gd")
const BannerScene := preload("ui/home_banner.tscn")

signal action(name: String, arg: String)

const EXAMPLES := [
	["tutorial.dlg", "Start here", "Fenn and Mr Dialogue introduce the dialogue format."],
	["example.dlg", "Basic lines", "Moods, pauses, formatting, and text effects."],
	["branching_demo.dlg", "Choices", "Questions, options, labels, and jumps."],
	["rpg_demo.dlg", "Variables", "Set values, display them, and check conditions."],
	["terminal_demo.dlg", "Game events", "Send a command from dialogue to your game."],
]

const SHORTCUTS := [
	["Ctrl+N", "New dialogue"], ["Ctrl+S", "Save"], ["Ctrl+E", "Switch Text / Graph"], ["F5", "Play in preview"],
	["Ctrl+Space", "Auto-complete"], ["Ctrl+F / Ctrl+H", "Find / replace"], ["Ctrl+G", "Go to line"], ["Ctrl+/", "Comment"],
	["Graph: right-click", "Add a node"], ["Graph: Del / Ctrl+C / Ctrl+V / Ctrl+D", "Delete / copy / paste / duplicate"],
]

var _recent_box: VBoxContainer
var _first_run: Control
var _primary: Button


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(20 * Style.scale()))
	center.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", int(18 * Style.scale()))
	margin.add_child(page)
	var banner: Control = BannerScene.instantiate()
	banner.custom_minimum_size.y *= Style.scale()
	page.add_child(banner)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", int(40 * Style.scale()))
	page.add_child(cols)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300 * Style.scale()
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	var fenn: TextureRect = Style.mascot("wave", 140)
	if fenn != null:
		left.add_child(fenn)
	left.add_child(Style.label("DialFox", 22, Style.pop("coral"), true))
	left.add_child(Style.note("Write conversations as text or as a graph, give them a look, and run them in your game."))
	left.add_child(Style.vspace(6))

	_first_run = Style.panel()
	var fr := VBoxContainer.new()
	_first_run.add_child(fr)
	fr.add_child(Style.pop_heading("First time here?", "yellow"))
	fr.add_child(Style.note("The tutorial is a short dialogue that teaches the basics. Play it with F5, then press Graph to see it as boxes and wires."))
	var tut := Style.button("Open the tutorial", "Play")
	tut.pressed.connect(func(): action.emit("open_file", _example_path("tutorial.dlg")))
	Style.primary(tut, Style.pop("yellow"))
	fr.add_child(tut)
	left.add_child(_first_run)

	left.add_child(Style.pop_heading("Create", "coral"))
	_primary = Style.button("New dialogue...", "Add", "Pick a starter template (Ctrl+N)")
	_primary.pressed.connect(func(): action.emit("new_dialogue", ""))
	Style.primary(_primary, Style.pop("coral"))
	left.add_child(_primary)
	var nc := Style.button("New character", "Node", "A speaker with colour, voice and portraits")
	nc.pressed.connect(func(): action.emit("new_character", ""))
	left.add_child(nc)
	var nt := Style.button("New theme", "Theme", "Start from Undertale, Visual Novel, RPG, ...")
	nt.pressed.connect(func(): action.emit("new_theme", ""))
	left.add_child(nt)
	left.add_child(Style.vspace(6))
	left.add_child(Style.pop_heading("Getting started", "teal"))
	var steps := Style.note("1. Create a character (optional; unknown names get a colour and voice automatically).\n2. Create a dialogue and press Play.\n3. In your game: DialFox.start(\"res://dialogue/my.dlg\")\n4. Pick a look in Themes.")
	left.add_child(steps)
	var guide := Style.button("Open the guide", "Help")
	guide.pressed.connect(func(): action.emit("goto", "docs"))
	left.add_child(guide)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 380 * Style.scale()
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	right.add_child(Style.pop_heading("Recent", "blue"))
	_recent_box = VBoxContainer.new()
	right.add_child(_recent_box)
	right.add_child(Style.vspace(8))
	right.add_child(Style.pop_heading("Examples", "orange"))
	for ex in EXAMPLES:
		var path: String = _example_path(String(ex[0]))
		var b := Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = String(ex[1])
		b.tooltip_text = String(ex[2])
		b.icon = Style.icon("TextFile")
		b.disabled = not FileAccess.file_exists(path)
		b.pressed.connect(func(): action.emit("open_file", path))
		right.add_child(b)
		var d := Style.note(String(ex[2]))
		d.add_theme_font_size_override("font_size", int(11 * Style.scale()))
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", int(28 * Style.scale()))
		pad.add_child(d)
		right.add_child(pad)
	right.add_child(Style.vspace(8))
	right.add_child(Style.pop_heading("Shortcuts", "green"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	for sc in SHORTCUTS:
		grid.add_child(Style.label(String(sc[0]), 0, Style.dim_text()))
		grid.add_child(Label.new())
		(grid.get_child(grid.get_child_count() - 1) as Label).text = String(sc[1])
	right.add_child(grid)
	set_recent([])


func _example_path(file_name: String) -> String:
	return DialogueSettings.addon_dir().path_join("examples").path_join(file_name)


func set_first_run(on: bool) -> void:
	if _first_run != null:
		_first_run.visible = on


func set_recent(paths: Array) -> void:
	for c in _recent_box.get_children():
		_recent_box.remove_child(c)
		c.queue_free()
	if paths.is_empty():
		_recent_box.add_child(Style.note("Files you open or save show up here."))
		return
	for p in paths:
		var b := Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = String(p).trim_prefix("res://")
		b.tooltip_text = String(p)
		b.icon = Style.icon("TextFile")
		b.clip_text = true
		b.pressed.connect(func(): action.emit("open_file", String(p)))
		_recent_box.add_child(b)
