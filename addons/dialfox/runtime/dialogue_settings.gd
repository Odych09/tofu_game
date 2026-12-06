@tool
class_name DialogueSettings
extends RefCounted

const KEY_VOICE_FOLDER := "dialfox/voice_folder"
const KEY_SFX_FOLDER := "dialfox/sfx_folder"
const KEY_MUSIC_FOLDER := "dialfox/music_folder"
const KEY_BACKGROUND_FOLDER := "dialfox/background_folder"
const KEY_SPEAKER_FOLDERS := "dialfox/speaker_folders"
const KEY_THEME_FOLDERS := "dialfox/theme_folders"
const KEY_DEFAULT_THEME := "dialfox/default_theme"
const KEY_NEW_FILE_FOLDER := "dialfox/default_dialogue_folder"
const KEY_VARIABLES_FILE := "dialfox/default_variables_file"
const KEY_AUTO_COMPLETE := "dialfox/auto_complete"

const DEFAULTS := {
	KEY_VOICE_FOLDER: "res://audio/voice",
	KEY_SFX_FOLDER: "res://audio/sfx",
	KEY_MUSIC_FOLDER: "res://audio/music",
	KEY_BACKGROUND_FOLDER: "res://dialogue/backgrounds",
	KEY_SPEAKER_FOLDERS: ["res://dialogue/speakers"],
	KEY_THEME_FOLDERS: ["res://dialogue/themes"],
	KEY_DEFAULT_THEME: "",
	KEY_NEW_FILE_FOLDER: "res://dialogue",
	KEY_VARIABLES_FILE: "res://dialogue/variables.json",
	KEY_AUTO_COMPLETE: true,
}


static func get_value(key: String) -> Variant:
	return ProjectSettings.get_setting(key, DEFAULTS[key])


static func get_speaker_folders() -> Array[String]:
	return _folders(KEY_SPEAKER_FOLDERS)


static func get_theme_folders() -> Array[String]:
	var out := _folders(KEY_THEME_FOLDERS)
	var bundled := addon_dir().path_join("resources/themes")
	if not out.has(bundled):
		out.append(bundled)
	return out


static func _folders(key: String) -> Array[String]:
	var out: Array[String] = []
	for f in ProjectSettings.get_setting(key, DEFAULTS[key]):
		var folder := String(f).strip_edges()
		if folder != "":
			out.append(folder)
	return out


static func addon_dir() -> String:
	return (DialogueSettings.new().get_script() as Script).resource_path.get_base_dir().get_base_dir()


static func register_defaults() -> void:
	_register(KEY_VOICE_FOLDER, TYPE_STRING, PROPERTY_HINT_DIR)
	_register(KEY_SFX_FOLDER, TYPE_STRING, PROPERTY_HINT_DIR)
	_register(KEY_MUSIC_FOLDER, TYPE_STRING, PROPERTY_HINT_DIR)
	_register(KEY_BACKGROUND_FOLDER, TYPE_STRING, PROPERTY_HINT_DIR)
	_register(KEY_NEW_FILE_FOLDER, TYPE_STRING, PROPERTY_HINT_DIR)
	_register(KEY_DEFAULT_THEME, TYPE_STRING, PROPERTY_HINT_FILE)
	_register(KEY_VARIABLES_FILE, TYPE_STRING, PROPERTY_HINT_FILE)
	_register(KEY_AUTO_COMPLETE, TYPE_BOOL, PROPERTY_HINT_NONE)
	_register(KEY_SPEAKER_FOLDERS, TYPE_PACKED_STRING_ARRAY, PROPERTY_HINT_NONE)
	_register(KEY_THEME_FOLDERS, TYPE_PACKED_STRING_ARRAY, PROPERTY_HINT_NONE)


static func _register(key: String, type: int, hint: int) -> void:
	var default: Variant = DEFAULTS[key]
	if type == TYPE_PACKED_STRING_ARRAY:
		default = PackedStringArray(default)
	if not ProjectSettings.has_setting(key):
		ProjectSettings.set_setting(key, default)
	ProjectSettings.set_initial_value(key, default)
	ProjectSettings.add_property_info({"name": key, "type": type, "hint": hint})
	ProjectSettings.set_as_basic(key, true)
