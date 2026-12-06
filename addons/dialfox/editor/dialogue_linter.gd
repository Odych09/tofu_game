@tool
extends RefCounted

const AUDIO_EXTENSIONS := ["", ".ogg", ".wav", ".mp3"]
const IMAGE_EXTENSIONS := ["", ".png", ".jpg", ".jpeg", ".webp"]


static func lint(text: String, context: Dictionary) -> Dictionary:
	var result := DialogueParser.analyze(text)
	var diag: Array = result["diagnostics"]
	var speakers: Dictionary = context.get("speakers", {})
	var paths: Dictionary = context.get("speaker_paths", {})
	var folders: Array = context.get("speaker_folders", [])
	var voice_folder := String(context.get("voice_folder", ""))
	var sfx_folder := String(context.get("sfx_folder", ""))
	var music_folder := String(context.get("music_folder", ""))
	var bg_folder := String(context.get("background_folder", ""))
	var theme_names: Array = context.get("theme_names", [])
	var seen_unknown := {}
	var seen_outside := {}

	var assigned := {}
	for v in context.get("known_vars", []):
		assigned[String(v)] = true
	for item in result["nodes"]:
		var n0: Dictionary = item
		if String(n0.get("type", "")) in ["set", "calc"]:
			assigned[String(n0.get("var", ""))] = true
	var seen_var := {}

	for item in result["nodes"]:
		var n: Dictionary = item
		var t := String(n.get("type", ""))
		var ln := int(n.get("src_line", 0))

		match t:
			"show", "hide":
				var nm := String(n.get("name", ""))
				var spk0: DialogueSpeaker = speakers.get(nm.to_lower(), null)
				if t == "show" and spk0 == null:
					diag.append(_d(ln, "warning", "'@show %s': no DialogueSpeaker called '%s', so there is no picture to show." % [nm, nm]))
				elif t == "show" and not spk0.has_portrait():
					diag.append(_d(ln, "warning", "'%s' has no portraits: nothing can be shown on the stage." % nm))
				elif t == "show":
					_check_mood(diag, spk0, nm, String(n.get("mood", "")), ln)
			"bg":
				var p := String(n.get("path", ""))
				if p != "" and p.to_lower() != "none" and not _exists(p, bg_folder, IMAGE_EXTENSIONS):
					diag.append(_d(ln, "warning", "Background '%s' not found in %s." % [p, bg_folder]))
			"music":
				var mn := String(n.get("name", ""))
				if mn != "" and mn.to_lower() != "stop" and not _exists(mn, music_folder, AUDIO_EXTENSIONS):
					diag.append(_d(ln, "info", "Music '%s' is not in %s (fine if you register it in DialFox.sfx_library)." % [mn, music_folder]))
			"play_sfx":
				_check_sfx(diag, String(n.get("name", "")), sfx_folder, ln)
			"theme":
				var tn := String(n.get("name", "")).to_lower().replace(" ", "_")
				if tn != "" and not theme_names.is_empty() and not theme_names.has(tn):
					diag.append(_d(ln, "warning", "No theme called '%s'. Known themes: %s." % [tn, ", ".join(theme_names)]))
			"if":
				var vn := String(n.get("var", ""))
				if vn != "" and not assigned.has(vn) and not seen_var.has(vn):
					seen_var[vn] = true
					diag.append(_d(ln, "info", "Variable '%s' is never set in this script (fine if your game sets it)." % vn))
		if t != "say" and t != "choice":
			continue

		var who := String(n.get("speaker", "")).strip_edges()
		var key := who.to_lower()
		var spk: DialogueSpeaker = speakers.get(key, null) if who != "" else null

		if who != "" and spk == null and not seen_unknown.has(key):
			seen_unknown[key] = true
			diag.append(_d(ln, "info", "No DialogueSpeaker resource for '%s': an auto-generated colour and beep voice will be used." % who))
		if spk != null and paths.has(key) and not seen_outside.has(key):
			var folder := String(paths[key]).get_base_dir()
			var registered := false
			for f in folders:
				if String(f).trim_suffix("/") == folder:
					registered = true
			if not registered:
				seen_outside[key] = true
				diag.append(_d(ln, "info", "Speaker '%s' lives in %s, which is not in the 'dialfox/speaker_folders' project setting. The game will only know it if you call DialFox.register_speaker()." % [who, folder]))

		_check_mood(diag, spk, who, String(n.get("mood", "")), ln)
		var clip := String(n.get("clip", ""))
		if clip != "" and voice_folder != "" and not _exists(clip, voice_folder, AUDIO_EXTENSIONS):
			diag.append(_d(ln, "warning", "Voice clip '%s' not found in %s: the line will fall back to beeps." % [clip, voice_folder]))
		var sfx := String(n.get("sfx", ""))
		if sfx != "":
			_check_sfx(diag, sfx, sfx_folder, ln)

		var parsed := DialogueBox.extract_commands(String(n.get("text", "")))
		for c in parsed["commands"]:
			var cmd: Dictionary = c
			var args: Array = cmd["args"]
			match String(cmd["cmd"]):
				"mood", "emote":
					if args.size() > 0:
						_check_mood(diag, spk, who, String(args[0]), ln)
				"sfx":
					if args.size() > 0:
						_check_sfx(diag, String(args[0]), sfx_folder, ln)
	diag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["line"]) < int(b["line"]))
	return result


static func _check_mood(diag: Array, spk: DialogueSpeaker, who: String, mood: String, ln: int) -> void:
	if spk == null or mood == "" or spk.portraits.is_empty():
		return
	if not spk.portraits.has(mood) and not spk.portraits.has(mood + "_talk"):
		diag.append(_d(ln, "info", "Speaker '%s' has no portrait for mood '%s' (the default mood '%s' is used)." % [who, mood, spk.default_mood]))


static func _check_sfx(diag: Array, sfx: String, folder: String, ln: int) -> void:
	if sfx != "" and folder != "" and not _exists(sfx, folder, AUDIO_EXTENSIONS):
		diag.append(_d(ln, "info", "Sound '%s' is not in %s (fine if you register it in DialFox.sfx_library)." % [sfx, folder]))


static func _exists(file_name: String, folder: String, extensions: Array) -> bool:
	for ext in extensions:
		var p = (file_name + ext) if file_name.begins_with("res://") else folder.path_join(file_name + ext)
		if ResourceLoader.exists(p):
			return true
	return false


static func _d(ln: int, severity: String, message: String) -> Dictionary:
	return {"line": ln, "severity": severity, "message": message}
