@tool
extends EditorPlugin

const MainScreenScript := preload("editor/dialogue_editor.gd")
const ExportScript := preload("editor/dialogue_export_plugin.gd")

const AUTOLOAD_NAME := "DialFox"
const META_SECTION := "dialfox"
const META_OWNS_AUTOLOAD := "owns_autoload"

var _editor: Control
var _export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	DialogueSettings.register_defaults()
	_editor = MainScreenScript.new()
	_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	EditorInterface.get_editor_main_screen().add_child(_editor)
	_make_visible(false)
	_export_plugin = ExportScript.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
	if _editor != null:
		_editor.shutdown()
		var parent := _editor.get_parent()
		if parent != null:
			parent.remove_child(_editor)
		_editor.queue_free()
		_editor = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _editor != null:
		_editor.visible = visible
		_editor.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED


func _get_plugin_name() -> String:
	return "DialFox"


func _get_plugin_icon() -> Texture2D:
	var path := (get_script() as Script).resource_path.get_base_dir().path_join("icons/dialogue.svg")
	if ResourceLoader.exists(path):
		var tex := load(path)
		if tex is Texture2D:
			return tex
	var theme := EditorInterface.get_editor_theme()
	for n in ["RichTextLabel", "Script", "Node"]:
		if theme.has_icon(n, "EditorIcons"):
			return theme.get_icon(n, "EditorIcons")
	return null


func _save_external_data() -> void:
	if _editor != null:
		_editor.save_all()


func _enable_plugin() -> void:
	var key := "autoload/" + AUTOLOAD_NAME
	var path := _manager_path()
	var es := EditorInterface.get_editor_settings()
	if ProjectSettings.has_setting(key):
		es.set_project_metadata(META_SECTION, META_OWNS_AUTOLOAD, false)
		var existing := String(ProjectSettings.get_setting(key)).trim_prefix("*")
		if existing != path:
			push_warning("DialFox: an Autoload named '%s' already points to %s. It was left untouched. Point it to %s to use this addon's runtime." % [AUTOLOAD_NAME, existing, path])
		return
	for setting in ProjectSettings.get_property_list():
		var n := String(setting["name"])
		if n.begins_with("autoload/") and String(ProjectSettings.get_setting(n)).trim_prefix("*") == path:
			es.set_project_metadata(META_SECTION, META_OWNS_AUTOLOAD, false)
			push_warning("DialFox: %s is already registered as '%s'. No second Autoload was added." % [path, n.trim_prefix("autoload/")])
			return
	add_autoload_singleton(AUTOLOAD_NAME, path)
	es.set_project_metadata(META_SECTION, META_OWNS_AUTOLOAD, true)


func _disable_plugin() -> void:
	var es := EditorInterface.get_editor_settings()
	var owns: bool = es.get_project_metadata(META_SECTION, META_OWNS_AUTOLOAD, false)
	var key := "autoload/" + AUTOLOAD_NAME
	if owns and ProjectSettings.has_setting(key) \
			and String(ProjectSettings.get_setting(key)).trim_prefix("*") == _manager_path():
		remove_autoload_singleton(AUTOLOAD_NAME)
	es.set_project_metadata(META_SECTION, META_OWNS_AUTOLOAD, false)


func _manager_path() -> String:
	return (get_script() as Script).resource_path.get_base_dir().path_join("runtime/dialogue_manager.gd")
