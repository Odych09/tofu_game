@tool
extends EditorExportPlugin


func _get_name() -> String:
	return "DialogueStudioExport"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var preset := get_export_preset()
	if preset != null and preset.get_include_filter().contains("dlg"):
		return
	for p in _collect("res://"):
		add_file(p, FileAccess.get_file_as_bytes(p), false)


func _collect(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() == "dlg":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_collect(dir.path_join(d)))
	return out
