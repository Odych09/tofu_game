extends Control

const DEMOS := [
	{"title": "Cartoon", "theme": "cartoon", "file": "example.dlg"},
	{"title": "Undertale", "theme": "undertale", "file": "undertale_demo.dlg"},
	{"title": "Deltarune", "theme": "deltarune", "file": "deltarune_demo.dlg"},
	{"title": "Visual Novel", "theme": "visual_novel", "file": "visual_novel_demo.dlg"},
	{"title": "Novel page", "theme": "novel", "file": "novel_demo.dlg"},
	{"title": "Speech bubble", "theme": "bubble", "file": "bubble_demo.dlg"},
	{"title": "Classic RPG", "theme": "classic_rpg", "file": "rpg_demo.dlg"},
	{"title": "Terminal", "theme": "terminal", "file": "terminal_demo.dlg"},
	{"title": "Soft", "theme": "soft", "file": "example.dlg"},
	{"title": "Parchment", "theme": "parchment", "file": "example.dlg"},
]

@onready var _log: RichTextLabel = $Margin/VBox/Log
@onready var _buttons: HFlowContainer = $Margin/VBox/Buttons

var _dm: Node
var _base: String
var _fenn_marker: ColorRect
var _mr_dialogue_marker: ColorRect


func _ready() -> void:
	_dm = get_node_or_null("/root/DialFox")
	if _dm == null:
		_log.text = "DialFox Autoload not found.\nEnable the plugin: Project > Project Settings > Plugins > DialFox."
		return
	_base = (get_script() as Script).resource_path.get_base_dir()
	_dm.register_speakers_in_folder(_base.path_join("speakers"))
	_dm.background_folder = _base.path_join("backgrounds")
	_dm.variables["player_name"] = "traveller"

	_fenn_marker = _marker(Vector2(260, 330), Color(0.98, 0.58, 0.12))
	_mr_dialogue_marker = _marker(Vector2(700, 330), Color(0.35, 0.68, 0.95))
	_fenn_marker.visible = false
	_mr_dialogue_marker.visible = false
	_dm.register_target("fenn", _fenn_marker)
	_dm.register_target("mr_dialogue", _mr_dialogue_marker)

	_dm.register_command("example_event", func(args: Array):
		_write("event: example_event %s  (your game code runs here)" % str(args)))

	_dm.command.connect(func(cmd: String, args: Array): _write("command: %s %s" % [cmd, str(args)]))
	_dm.choice_made.connect(func(i: int, option: Dictionary): _write("choice %d: %s" % [i, option.get("text", "")]))
	_dm.dialogue_finished.connect(_on_finished)

	for demo in DEMOS:
		var b := Button.new()
		b.text = demo["title"]
		b.pressed.connect(_start.bind(demo))
		_buttons.add_child(b)
	_write("Pick a theme. Click / Enter advances, hold Esc to fast-forward.")


func _marker(pos: Vector2, color: Color) -> ColorRect:
	var m := ColorRect.new()
	m.color = color
	m.size = Vector2(60, 90)
	m.position = pos
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	return m


func _start(demo: Dictionary) -> void:
	if _dm.is_active:
		return
	_dm.set_style_by_name(demo["theme"])
	_fenn_marker.visible = demo["theme"] == "bubble"
	_mr_dialogue_marker.visible = demo["theme"] == "bubble"
	_buttons.get_parent().get_parent().visible = demo["theme"] != "novel"
	_dm.start(_base.path_join(demo["file"]))


func _on_finished() -> void:
	_fenn_marker.visible = false
	_mr_dialogue_marker.visible = false
	_buttons.get_parent().get_parent().visible = true
	_write("finished. variables = %s" % str(_dm.variables))


func _write(text: String) -> void:
	_log.append_text(text.replace("[", "[lb]") + "\n")
