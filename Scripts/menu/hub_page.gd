extends TvPage

@onready var play_button: Button = %PlayButton
@onready var settings_button: Button = %SettingsButton
@onready var achievements_button: Button = %AchievementsButton
@onready var codes_button: Button = %CodesButton
@onready var quit_button: Button = %QuitButton
@onready var stats_label: Label = %StatsLabel
@onready var portrait_frame: Control = %PortraitFrame

var buttons_by_page := {}


func _ready() -> void:
	buttons_by_page = {
		&"worlds": play_button,
		&"settings": settings_button,
		&"achievements": achievements_button,
		&"cheats": codes_button,
	}
	for page_name in buttons_by_page:
		buttons_by_page[page_name].pressed.connect(page_requested.emit.bind(page_name))
	quit_button.visible = not OS.has_feature("web")
	quit_button.pressed.connect(func() -> void: ScreenWipe.quit_game(get_tree()))
	portrait_frame.pivot_offset = portrait_frame.size / 2.0


func open(came_from: StringName = &"") -> void:
	focus_on_open = buttons_by_page.get(came_from, play_button)
	super.open(came_from)


func refresh() -> void:
	stats_label.text = "ENEMIES SQUASHED  %d\nACHIEVEMENTS  %d / %d" % [SaveData.get_kills(), Achievements.unlocked_count(), Achievements.total_count()]
