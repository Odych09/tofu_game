@tool
extends RefCounted


const Data := preload("dialogue_completion_data.gd")

enum Kind { SPEAKER, COMMAND, EFFECT, VARIABLE, LABEL, VALUE, TAG, SNIPPET }


static func suggest(before: String, data: Dictionary) -> Array:
	var out: Array = []
	var stripped := before.strip_edges(true, false)
	var lead := before.length() - stripped.length()
	var is_command_line := stripped.begins_with("@")

	if stripped.begins_with("#"):
		return out

	var brace := before.rfind("{")
	if brace > before.rfind("}") and not is_command_line:
		_in_braces(out, before, brace, data)
		return out

	var square := before.rfind("[")
	if square > before.rfind("]") and not is_command_line:
		_in_square(out, before, square, data)
		return out

	var arrow := before.rfind("=>")
	if arrow != -1:
		var tail := before.substr(arrow + 2)
		var word := tail.strip_edges(true, false)
		if not word.contains(" "):
			var from := before.length() - word.length()
			for label in data.get("labels", []):
				_push(out, before, Kind.LABEL, String(label), String(label), from)
			_push(out, before, Kind.LABEL, "end", "end", from)
			return out

	if not is_command_line and before.rfind("@if ") > 0:
		_conditions(out, before, data)
		return out

	if is_command_line:
		_in_command(out, before, stripped, lead, data)
		return out

	if stripped.begins_with("~") or stripped.begins_with("?") or stripped.begins_with("-"):
		return out

	var paren := before.rfind("(")
	if paren != -1 and before.rfind(")") < paren:
		_in_tags(out, before, paren, data)
		return out

	if not before.contains(":"):
		for speaker in data.get("speakers", []):
			_push(out, before, Kind.SPEAKER, String(speaker), String(speaker), lead)
		for snippet in Data.SNIPPETS:
			_push(out, before, Kind.SNIPPET, snippet["label"], snippet["text"], lead,
				{"select": snippet["select"], "detail": snippet["detail"]})
	return out


static func hint(before: String) -> String:
	var stripped := before.strip_edges(true, false)
	var is_command_line := stripped.begins_with("@")

	var brace := before.rfind("{")
	if brace > before.rfind("}") and not is_command_line:
		var inner := before.substr(brace + 1)
		if inner.begins_with("$"):
			return "{$variable}   print a variable"
		if inner.begins_with("="):
			return "{=expression}   print a calculation, like {=gold * 2}"
		var info: Dictionary = Data.INLINE.get(inner.get_slice(" ", 0), {})
		return String(info.get("usage", ""))

	var square := before.rfind("[")
	if square > before.rfind("]") and not is_command_line:
		var tag := before.substr(square + 1).get_slice("=", 0).trim_prefix("/")
		if Data.EFFECTS.has(tag):
			return "[%s]text[/%s]   %s" % [tag, tag, Data.EFFECTS[tag]]
		return ""

	if is_command_line:
		var cmd := stripped.substr(1).get_slice(" ", 0).to_lower()
		return String(DialogueParser.COMMAND_HELP.get(cmd, ""))

	var paren := before.rfind("(")
	if paren != -1 and before.rfind(")") < paren and not before.contains(":"):
		var piece := before.substr(paren + 1)
		piece = piece.substr(piece.rfind(",") + 1).strip_edges()
		var key := piece.get_slice("=", 0)
		if Data.LINE_TAGS.has(key):
			return String(Data.LINE_TAGS[key]["usage"])
		return "Name (mood, left|right|center, voice=, auto=, speed=, pitch=, shake=, sfx=, noprefix): text"
	return ""


static func opens_after_separator(before: String) -> bool:
	var stripped := before.strip_edges(true, false)
	var is_command_line := stripped.begins_with("@")

	var brace := before.rfind("{")
	if brace > before.rfind("}") and not is_command_line:
		var cmd := before.substr(brace + 1).get_slice(" ", 0)
		return Data.INLINE.has(cmd) and Data.INLINE[cmd].has("args")

	var arrow := before.rfind("=>")
	if arrow != -1 and before.substr(arrow + 2).strip_edges() == "":
		return true

	if is_command_line:
		var cmd := stripped.substr(1).get_slice(" ", 0).to_lower()
		return cmd == "if" or Data.AT_ARGS.has(cmd)

	var paren := before.rfind("(")
	return paren != -1 and before.rfind(")") < paren and not before.contains(":")


static func closest(word: String, candidates: Array) -> String:
	return DialogueParser.closest(word, candidates)


static func _in_braces(out: Array, before: String, brace: int, data: Dictionary) -> void:
	var inner := before.substr(brace + 1)
	if inner.begins_with("$"):
		for v in data.get("variables", []):
			_push(out, before, Kind.VARIABLE, String(v), String(v), brace + 2, {"finish": "}"})
		return
	if inner.begins_with("="):
		var start := before.length() - _tail_word(before).length()
		for v in data.get("variables", []):
			_push(out, before, Kind.VARIABLE, String(v), String(v), start)
		return
	if not inner.contains(" "):
		for cmd in Data.INLINE:
			var entry: Dictionary = Data.INLINE[cmd]
			var takes_value: bool = entry["arg"]
			_push(out, before, Kind.COMMAND, cmd, cmd + (" " if takes_value else ""), brace + 1, {
				"chain": entry.has("args"),
				"finish": "" if takes_value else "}",
				"detail": entry["usage"],
			})
		return
	var info: Dictionary = Data.INLINE.get(inner.get_slice(" ", 0), {})
	var kinds: Array = info.get("args", [])
	if not kinds.is_empty():
		var start := before.length() - inner.substr(inner.rfind(" ") + 1).length()
		_values(out, before, kinds[0], data, start, String(data.get("speaker", "")), {"finish": "}"})


static func _in_square(out: Array, before: String, square: int, data: Dictionary) -> void:
	var inner := before.substr(square + 1)
	if inner.begins_with("/"):
		for tag in _open_tags(before.substr(0, square)):
			_push(out, before, Kind.EFFECT, tag, tag, square + 2, {"finish": "]"})
		return
	if inner.contains("="):
		var tag := inner.get_slice("=", 0)
		if Data.EFFECT_ARGS.has(tag):
			_values(out, before, Data.EFFECT_ARGS[tag], data, square + 1 + tag.length() + 1, "",
				{"finish": "]", "pair": tag})
		return
	if inner.contains(" "):
		return
	for tag in Data.EFFECTS:
		var takes_value: bool = Data.EFFECT_ARGS.has(tag)
		_push(out, before, Kind.EFFECT, tag, tag + ("=" if takes_value else ""), square + 1, {
			"chain": takes_value,
			"pair": "" if takes_value else tag,
			"detail": Data.EFFECTS[tag],
		})


static func _in_command(out: Array, before: String, stripped: String, lead: int, data: Dictionary) -> void:
	var rest := stripped.substr(1)
	if not rest.contains(" "):
		for command in DialogueParser.COMMAND_HELP:
			var help := String(DialogueParser.COMMAND_HELP[command])
			var takes_args := help.get_slice("   -", 0).strip_edges().contains(" ")
			_push(out, before, Kind.COMMAND, String(command), String(command) + (" " if takes_args else ""), lead + 1, {
				"chain": Data.AT_ARGS.has(command) or command == "if",
				"detail": help,
			})
		return

	var cmd := rest.get_slice(" ", 0).to_lower()
	var args_text := rest.substr(cmd.length() + 1)
	var word := args_text.substr(args_text.rfind(" ") + 1)
	var start := before.length() - word.length()

	if cmd == "if":
		_conditions(out, before, data)
		return
	if cmd == "set" or cmd == "calc":
		for v in data.get("variables", []):
			_push(out, before, Kind.VARIABLE, String(v), String(v), start)
		return

	var kinds: Array = Data.AT_ARGS.get(cmd, [])
	if kinds.is_empty():
		return
	var index := args_text.split(" ").size() - 1
	var repeats: bool = Data.AT_REPEAT.has(cmd)
	if index >= kinds.size() and not repeats:
		return
	var kind: String = kinds[mini(index, kinds.size() - 1)]
	var more := repeats or index + 1 < kinds.size()
	var who := args_text.get_slice(" ", 0) if cmd == "show" else String(data.get("speaker", ""))
	if cmd == "show" and index >= 1:
		_values(out, before, "sides", data, start, who, {}, more)
		_values(out, before, "moods", data, start, who, {}, more)
		return
	_values(out, before, kind, data, start, who, {}, more)


static func _in_tags(out: Array, before: String, paren: int, data: Dictionary) -> void:
	var who := before.substr(0, paren).strip_edges()
	var inner := before.substr(paren + 1)
	var comma := inner.rfind(",")
	var piece := inner.substr(comma + 1)
	var start := paren + 1 + comma + 1 + (piece.length() - piece.strip_edges(true, false).length())
	piece = piece.strip_edges(true, false)

	if piece.contains("="):
		var key := piece.get_slice("=", 0)
		var wanted: Dictionary = Data.LINE_TAGS.get(key, {})
		for kind in wanted.get("args", []):
			_values(out, before, kind, data, start + key.length() + 1, who, {})
		return

	var moods: Callable = data.get("moods", Callable())
	if moods.is_valid() and who != "":
		for mood in moods.call(who):
			_push(out, before, Kind.VALUE, String(mood), String(mood), start, {"detail": "mood"})
	for tag in Data.LINE_TAGS:
		var info: Dictionary = Data.LINE_TAGS[tag]
		var takes_value: bool = info["arg"]
		_push(out, before, Kind.TAG, tag, tag + ("=" if takes_value else ""), start, {
			"chain": takes_value and info.has("args"),
			"detail": info["usage"],
		})


static func _conditions(out: Array, before: String, data: Dictionary) -> void:
	var start := before.length() - _tail_word(before).length()
	for v in data.get("variables", []):
		_push(out, before, Kind.VARIABLE, String(v), String(v), start)
	for word in ["and", "or", "not"]:
		_push(out, before, Kind.COMMAND, word, word, start)


static func _values(out: Array, before: String, kind: String, data: Dictionary, start: int, who: String,
		extra: Dictionary, more: bool = false) -> void:
	var names: Array = []
	var item_kind := Kind.VALUE
	match kind:
		"speakers":
			names = data.get("speakers", [])
			item_kind = Kind.SPEAKER
		"variables":
			names = data.get("variables", [])
			item_kind = Kind.VARIABLE
		"labels":
			names = data.get("labels", [])
			item_kind = Kind.LABEL
		"themes":
			names = data.get("themes", [])
		"sides":
			names = Data.SIDES
		"colors":
			names = Data.COLORS
		"backgrounds":
			names = ["none"] + Array(data.get("backgrounds", []))
		"music":
			names = ["stop"] + Array(data.get("music", []))
		"sounds":
			names = data.get("sounds", [])
		"moods":
			var moods: Callable = data.get("moods", Callable())
			if moods.is_valid() and who != "":
				names = moods.call(who)
	for n in names:
		var opts := extra.duplicate()
		if more:
			opts["chain"] = true
		_push(out, before, item_kind, String(n), String(n) + (" " if more else ""), start, opts)


static func _push(out: Array, before: String, kind: Kind, label: String, insert: String, from: int,
		extra: Dictionary = {}) -> void:
	from = clampi(from, 0, before.length())
	if not _is_subsequence(before.substr(from), label):
		return
	for existing in out:
		if existing["label"] == label and existing["kind"] == kind:
			return
	var item := {
		"kind": kind, "label": label, "insert": insert, "from": from,
		"chain": false, "finish": "", "pair": "", "select": "", "detail": "",
	}
	item.merge(extra, true)
	out.append(item)


static func _is_subsequence(typed: String, label: String) -> bool:
	if typed.is_empty():
		return true
	var t := typed.to_lower()
	var l := label.to_lower()
	var at := 0
	for i in l.length():
		if l[i] == t[at]:
			at += 1
			if at == t.length():
				return true
	return false


static func is_word_char(c: String) -> bool:
	return not c.is_empty() and _is_word(c)


static func _is_word(c: String) -> bool:
	return c == "_" or (c >= "0" and c <= "9") or c.to_upper() != c.to_lower() or c.unicode_at(0) > 127


static func _tail_word(text: String) -> String:
	var i := text.length()
	while i > 0 and _is_word(text.substr(i - 1, 1)):
		i -= 1
	return text.substr(i)


static func _open_tags(text: String) -> Array:
	var re := RegEx.new()
	re.compile("\\[(/?)([A-Za-z_][A-Za-z0-9_]*)")
	var stack: Array = []
	for m in re.search_all(text):
		var tag := m.get_string(2)
		if m.get_string(1) == "/":
			var i := stack.rfind(tag)
			if i != -1:
				stack.remove_at(i)
		elif Data.EFFECTS.has(tag):
			stack.append(tag)
	stack.reverse()
	return stack
