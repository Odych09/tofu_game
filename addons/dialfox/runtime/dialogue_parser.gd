@tool
class_name DialogueParser
extends RefCounted

static var _speaker_re: RegEx
static var _expr_re: RegEx
const OPS := ["==", "!=", ">=", "<=", ">", "<"]
const ASSIGN_OPS := ["+=", "-=", "*=", "/=", "="]
const SIDES := ["left", "right", "center"]

const COMMAND_HELP := {
	"speaker": "@speaker Name   - set the speaker for the following lines",
	"set": "@set name = value   (also += -= *= /=)",
	"calc": "@calc name = expression   (e.g. gold * 2 + bonus)",
	"if": "@if condition => label   (gold >= 5, has_key, a and not b)",
	"random": "@random label_a label_b ...   - jump to a random label",
	"event": "@event name args...   - your event handler / the command signal",
	"wait": "@wait seconds",
	"end": "@end   - stop the dialogue",
	"show": "@show Name [left|center|right] [mood]   - put a character on the stage",
	"hide": "@hide Name   - take a character off the stage",
	"bg": "@bg image_name_or_path [seconds] | @bg none   - change the background",
	"fade": "@fade [color] [seconds]   - fade the screen out",
	"unfade": "@unfade [seconds]   - fade the screen back in",
	"music": "@music name | @music stop",
	"sfx": "@sfx name   - play a sound",
	"shake": "@shake [amount] [seconds]",
	"flash": "@flash   - white screen flash",
	"theme": "@theme name   - switch to another dialogue theme",
	"clear": "@clear   - empty the page (novel layout)",
}

const BUILTIN_TAGS := ["blip", "voice", "clip", "silent", "mute", "left", "right", "center", "auto",
	"speed", "pitch", "shake", "sfx", "mood", "noprefix"]

const _PAIRED_TAGS := [
	"b", "i", "u", "s", "code", "p", "center", "left", "right", "fill", "indent", "url", "hint",
	"font", "font_size", "dropcap", "opentype_features", "lang", "table", "cell", "ul", "ol", "img",
	"color", "bgcolor", "fgcolor", "outline_size", "outline_color", "char", "wave", "tornado",
	"shake", "fade", "rainbow", "pulse", "bounce", "shiver", "jelly", "swing", "glitch", "flicker", "pop",
]
const _SINGLE_TAGS := ["lb", "rb"]


static func parse(source: String) -> Array:
	return _parse(source, {"report": false, "diag": []}, false)


static func parse_document(source: String) -> Array:
	return _parse(source, {"report": false, "diag": [], "doc": true}, true)


static func parse_condition(cond: String) -> Dictionary:
	var c := cond.strip_edges()
	if needs_expression(c):
		return {"expr": c, "var": "", "op": "expr", "value": true}
	for op in OPS:
		var at := c.find(op)
		if at != -1:
			return {"var": c.substr(0, at).strip_edges(), "op": op, "value": to_value(c.substr(at + op.length()).strip_edges())}
	return {"var": c, "op": "truthy", "value": true}


static func analyze(source: String) -> Dictionary:
	var ctx := {"report": true, "diag": []}
	var nodes := _parse(source, ctx, true)
	var diag: Array = ctx["diag"]
	var labels := _post_check(nodes, diag)
	diag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["line"]) < int(b["line"]))
	return {"nodes": nodes, "diagnostics": diag, "labels": labels}


# A line is "Name (tags): text" only when the name is short (24 characters at most, made of
# letters, digits, spaces, apostrophes and hyphens), so a long sentence that happens to contain
# a colon stays a plain line. "\:" escapes a colon, and an all-digit name is rejected so
# a time like "12:30" is not read as a speaker.
static func match_speaker(line: String) -> RegExMatch:
	if _speaker_re == null:
		_speaker_re = RegEx.new()
		_speaker_re.compile("^([\\p{L}\\p{N}_][\\p{L}\\p{N}_' \\-]{0,23}?)\\s*(?:\\(([^)]*)\\))?\\s*:\\s*(.*)$")
	if line.contains("\\:"):
		return null
	var m := _speaker_re.search(line)
	if m != null and m.get_string(1).strip_edges().is_valid_int():
		return null
	return m


# Simple conditions (one variable, one operator, one value) are compared directly. Anything with
# and/or/not, parentheses or "!" has to go through Godot's Expression class instead.
static func needs_expression(cond: String) -> bool:
	if _expr_re == null:
		_expr_re = RegEx.new()
		_expr_re.compile("\\b(and|or|not)\\b|&&|\\|\\||\\(|!(?!=)")
	return _expr_re.search(cond) != null


# Turns .dlg text into a flat list of nodes. A line with no speaker continues the previous one,
# and "_" as a speaker name clears it.
#   track: store each node's source line span (src_line / src_end). The graph editor uses the
#          spans to write untouched lines back exactly as they were.
#   ctx["doc"]: also keep node types the runtime does not need (speaker_set, raw, the
#          "explicit" flag) so the original file can be rebuilt from the nodes.
# A blank line ends an option list, so "- " lines after a gap are ordinary text.
static func _parse(source: String, ctx: Dictionary, track: bool) -> Array:
	var report: bool = ctx["report"]
	var doc: bool = ctx.get("doc", false)
	var nodes: Array = []
	var last_speaker := ""
	var choice: Dictionary = {}
	var lines := source.replace("\r", "").split("\n")

	for ln in lines.size():
		var line := String(lines[ln]).strip_edges()
		if line == "":
			choice = {}
			continue
		if line.begins_with("#") or line.begins_with("//"):
			continue

		if not choice.is_empty() and line.begins_with("- "):
			var opt_text := line.substr(2).strip_edges()
			var cond := ""
			var at_if := opt_text.rfind(" @if ")
			if at_if != -1:
				cond = opt_text.substr(at_if + 5).strip_edges()
				opt_text = opt_text.substr(0, at_if).strip_edges()
			var goto := ""
			var arrow := opt_text.rfind("=>")
			if arrow != -1:
				goto = opt_text.substr(arrow + 2).strip_edges()
				opt_text = opt_text.substr(0, arrow).strip_edges()
			elif report:
				_note(ctx, ln, "warning", "Option has no '=> label': picking it just continues with the next line.")
			var opt := {"text": opt_text, "goto": goto}
			if cond != "":
				opt["cond"] = cond
			if track:
				opt["src_line"] = ln
				choice["src_end"] = ln
			choice["options"].append(opt)
			continue
		choice = {}

		var node: Dictionary = {}
		if line.begins_with("~"):
			node = {"type": "label", "name": line.substr(1).strip_edges()}
		elif line.begins_with("=>"):
			node = {"type": "jump", "to": line.substr(2).strip_edges()}
		elif line.begins_with("?"):
			choice = {"type": "choice", "speaker": last_speaker, "text": _unescape(line.substr(1).strip_edges()), "options": []}
			if track:
				choice["src_end"] = ln
			node = choice
		elif line.begins_with("@"):
			var n := _parse_command(line.substr(1).strip_edges(), ctx, ln)
			if n.get("type", "") == "speaker":
				last_speaker = "" if String(n["name"]) == "_" else String(n["name"])
				if doc:
					node = {"type": "speaker_set", "name": n["name"]}
			elif n.is_empty():
				# Unknown command: ignored at runtime, but document mode keeps the line verbatim so
				# the graph editor does not delete it on save.
				if doc:
					node = {"type": "raw", "text": line}
			else:
				node = n
		else:
			node = {"type": "say", "speaker": last_speaker, "text": ""}
			var m := match_speaker(line)
			if m:
				var who := m.get_string(1).strip_edges()
				last_speaker = "" if who == "_" else who
				node["speaker"] = last_speaker
				if doc:
					node["explicit"] = true
				if m.get_string(2) != "":
					_apply_tags(node, m.get_string(2), ctx, ln)
				node["text"] = _unescape(m.get_string(3))
			else:
				if doc:
					node["explicit"] = false
				node["text"] = _unescape(line.replace("\\:", ":"))
		if not node.is_empty():
			if track:
				node["src_line"] = ln
				if not node.has("src_end"):
					node["src_end"] = ln
			nodes.append(node)
	return nodes


static func _unescape(s: String) -> String:
	return s.replace("\\n", "\n")


static func _apply_tags(node: Dictionary, tag_string: String, ctx: Dictionary, ln: int) -> void:
	var report: bool = ctx["report"]
	for raw in tag_string.split(","):
		var t := raw.strip_edges()
		if t == "":
			continue
		var key := t.to_lower()
		var val := ""
		if t.contains("="):
			key = t.get_slice("=", 0).strip_edges().to_lower()
			val = t.substr(t.find("=") + 1).strip_edges()
		if report and key in ["auto", "speed", "pitch", "shake"] and val != "" and not val.is_valid_float():
			_note(ctx, ln, "warning", "Tag '%s' expects a number (got '%s')." % [key, val])
		match key:
			"blip": node["voice_mode"] = "blip"
			"voice", "clip":
				node["voice_mode"] = "clip"
				if val != "":
					node["clip"] = val
				elif report:
					_note(ctx, ln, "warning", "'%s' needs a clip name, e.g. voice=intro_01. Falling back to beeps." % key)
			"silent", "mute": node["voice_mode"] = "none"
			"left", "right", "center": node["side"] = key
			"auto": node["auto"] = float(val) if val != "" else 1.5
			"speed": node["speed"] = float(val)
			"pitch": node["pitch"] = float(val)
			"shake": node["shake"] = float(val) if val != "" else 6.0
			"sfx": node["sfx"] = val
			"noprefix": node["noprefix"] = true
			"mood": node["mood"] = val
			_: node["mood"] = t


static func _split_assignment(rest: String) -> Dictionary:
	var i := 0
	while i < rest.length():
		var two := rest.substr(i, 2)
		if two in ["+=", "-=", "*=", "/="]:
			return {"var": rest.substr(0, i).strip_edges(), "op": two, "value": rest.substr(i + 2).strip_edges()}
		if rest[i] == "=":
			return {"var": rest.substr(0, i).strip_edges(), "op": "=", "value": rest.substr(i + 1).strip_edges()}
		i += 1
	return {}


static func _parse_command(cmd: String, ctx: Dictionary, ln: int) -> Dictionary:
	var report: bool = ctx["report"]
	var cmd_name := cmd.get_slice(" ", 0).to_lower()
	var rest := cmd.substr(cmd_name.length()).strip_edges()
	var parts := rest.split(" ", false)
	match cmd_name:
		"speaker":
			if report and rest == "":
				_note(ctx, ln, "warning", "'@speaker' needs a name.")
			return {"type": "speaker", "name": rest}
		"end":
			return {"type": "end"}
		"wait":
			if report and not rest.is_valid_float():
				_note(ctx, ln, "warning", "'@wait' needs a number of seconds, e.g. '@wait 1.0'.")
			return {"type": "wait", "time": float(rest)}
		"event":
			var args: Array = []
			for i in range(1, parts.size()):
				args.append(parts[i])
			if report and parts.size() == 0:
				_note(ctx, ln, "warning", "'@event' needs a name, e.g. '@event open_door'.")
			return {"type": "event", "name": parts[0] if parts.size() > 0 else "", "args": args}
		"set":
			var a := _split_assignment(rest)
			if a.is_empty():
				_issue(ctx, ln, "error", "'@set' needs 'name = value', 'name += n' or 'name -= n'  (%s)" % cmd)
				return {}
			if report and String(a["var"]) == "":
				_note(ctx, ln, "error", "'@set' needs a variable name before '%s'." % a["op"])
			return {"type": "set", "var": a["var"], "op": a["op"], "value": to_value(String(a["value"]))}
		"calc":
			var a := _split_assignment(rest)
			if a.is_empty() or String(a["op"]) != "=":
				_issue(ctx, ln, "error", "'@calc' needs 'name = expression'  (%s)" % cmd)
				return {}
			return {"type": "calc", "var": a["var"], "expr": a["value"]}
		"if":
			var arrow := rest.rfind("=>")
			if arrow == -1:
				_issue(ctx, ln, "error", "'@if' needs '=> label'  (%s)" % cmd)
				return {}
			var goto := rest.substr(arrow + 2).strip_edges()
			var cond := rest.substr(0, arrow).strip_edges()
			if needs_expression(cond):
				return {"type": "if", "expr": cond, "var": "", "op": "expr", "value": true, "goto": goto}
			for op in OPS:
				var at := cond.find(op)
				if at != -1:
					return {"type": "if", "var": cond.substr(0, at).strip_edges(), "op": op,
						"value": to_value(cond.substr(at + op.length()).strip_edges()), "goto": goto}
			return {"type": "if", "var": cond, "op": "truthy", "value": true, "goto": goto}
		"random":
			if report and parts.is_empty():
				_note(ctx, ln, "warning", "'@random' needs at least one label.")
			return {"type": "random", "targets": Array(parts)}
		"show":
			if report and parts.is_empty():
				_note(ctx, ln, "warning", "'@show' needs a character name.")
			var pos := ""
			var mood := ""
			for i in range(1, parts.size()):
				if String(parts[i]).to_lower() in SIDES:
					pos = String(parts[i]).to_lower()
				else:
					mood = parts[i]
			return {"type": "show", "name": parts[0] if parts.size() > 0 else "", "pos": pos, "mood": mood}
		"hide":
			return {"type": "hide", "name": rest}
		"bg":
			if report and rest == "":
				_note(ctx, ln, "warning", "'@bg' needs an image name/path, or 'none'.")
			var t := 0.5
			if parts.size() > 1 and String(parts[1]).is_valid_float():
				t = float(parts[1])
			return {"type": "bg", "path": parts[0] if parts.size() > 0 else "none", "time": t}
		"fade":
			var color := "black"
			var t := 0.6
			for p in parts:
				if String(p).is_valid_float():
					t = float(p)
				else:
					color = p
			return {"type": "fade", "to": true, "color": color, "time": t}
		"unfade":
			return {"type": "fade", "to": false, "color": "black", "time": float(rest) if rest.is_valid_float() else 0.6}
		"music":
			if report and rest == "":
				_note(ctx, ln, "warning", "'@music' needs a name or 'stop'.")
			return {"type": "music", "name": rest}
		"sfx":
			if report and rest == "":
				_note(ctx, ln, "warning", "'@sfx' needs a sound name.")
			return {"type": "play_sfx", "name": rest}
		"shake":
			return {"type": "shake", "amp": float(parts[0]) if parts.size() > 0 else 8.0,
				"time": float(parts[1]) if parts.size() > 1 else 0.4}
		"flash":
			return {"type": "flash"}
		"theme":
			if report and rest == "":
				_note(ctx, ln, "warning", "'@theme' needs a theme name.")
			return {"type": "theme", "name": rest}
		"clear":
			return {"type": "clear"}
	var guess := closest(cmd_name, COMMAND_HELP.keys())
	_issue(ctx, ln, "error", "unknown command '@%s'%s" % [cmd, " (did you mean '@%s'?)" % guess if guess != "" else ""])
	return {}


static func to_value(s: String) -> Variant:
	if s == "true": return true
	if s == "false": return false
	if s.is_valid_int(): return s.to_int()
	if s.is_valid_float(): return s.to_float()
	if s.length() >= 2 and ((s.begins_with("\"") and s.ends_with("\"")) or (s.begins_with("'") and s.ends_with("'"))):
		return s.substr(1, s.length() - 2)
	return s


static func closest(word: String, candidates: Array) -> String:
	var w := word.to_lower()
	if w.is_empty():
		return ""
	var limit := 1 if w.length() <= 4 else 2
	var best := ""
	var best_distance := limit + 1
	for candidate in candidates:
		var c := String(candidate).to_lower()
		if c == w or absi(c.length() - w.length()) > limit:
			continue
		var d := _edit_distance(w, c)
		if d < best_distance:
			best_distance = d
			best = String(candidate)
	return best


static func _edit_distance(a: String, b: String) -> int:
	var grid: Array = []
	for i in a.length() + 1:
		var row: Array = []
		row.resize(b.length() + 1)
		row[0] = i
		grid.append(row)
	for j in b.length() + 1:
		grid[0][j] = j
	for i in range(1, a.length() + 1):
		for j in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			var best: int = mini(mini(grid[i - 1][j] + 1, grid[i][j - 1] + 1), grid[i - 1][j - 1] + cost)
			if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
				best = mini(best, grid[i - 2][j - 2] + 1)
			grid[i][j] = best
	return grid[a.length()][b.length()]


static func _issue(ctx: Dictionary, ln: int, severity: String, message: String) -> void:
	if ctx["report"] or ctx.get("doc", false):
		_note(ctx, ln, severity, message)
	else:
		push_warning("DialogueParser: " + message)


static func _note(ctx: Dictionary, ln: int, severity: String, message: String) -> void:
	(ctx["diag"] as Array).append({"line": ln, "severity": severity, "message": message})


static func _post_check(nodes: Array, diag: Array) -> Dictionary:
	var labels := {}
	for item in nodes:
		var n: Dictionary = item
		if n.get("type", "") != "label":
			continue
		var label_name := String(n["name"])
		var ln := int(n.get("src_line", 0))
		if label_name == "":
			diag.append({"line": ln, "severity": "error", "message": "Label needs a name: '~ my_label'."})
		elif labels.has(label_name):
			diag.append({"line": ln, "severity": "warning", "message": "Duplicate label '%s' (first defined on line %d)." % [label_name, int(labels[label_name]) + 1]})
		else:
			labels[label_name] = ln

	for item in nodes:
		var n: Dictionary = item
		var ln := int(n.get("src_line", 0))
		match String(n.get("type", "")):
			"jump":
				if String(n.get("to", "")) == "":
					diag.append({"line": ln, "severity": "error", "message": "'=>' needs a label to jump to (or 'end')."})
				else:
					_check_target(String(n["to"]), ln, labels, diag)
			"if":
				_check_target(String(n.get("goto", "")), ln, labels, diag)
			"random":
				for t in n.get("targets", []):
					_check_target(String(t), ln, labels, diag)
			"say":
				_check_text(String(n.get("text", "")), ln, diag)
			"choice":
				_check_text(String(n.get("text", "")), ln, diag)
				var opts: Array = n.get("options", [])
				if opts.is_empty():
					diag.append({"line": ln, "severity": "error", "message": "Choice has no options. Add lines like '- Yes => label' right below it."})
				for o in opts:
					var od: Dictionary = o
					var oln := int(od.get("src_line", ln))
					if String(od.get("goto", "")) != "":
						_check_target(String(od["goto"]), oln, labels, diag)
					_check_text(String(od.get("text", "")), oln, diag)
	return labels


static func _check_target(target: String, ln: int, labels: Dictionary, diag: Array) -> void:
	if target == "" or target.to_lower() == "end":
		return
	if not labels.has(target):
		diag.append({"line": ln, "severity": "error", "message": "No label called '%s' ('~ %s' is missing)." % [target, target]})


static func _check_text(text: String, ln: int, diag: Array) -> void:
	var depth := 0
	for ch in text:
		if ch == "{":
			depth += 1
		elif ch == "}" and depth > 0:
			depth -= 1
	if depth > 0:
		diag.append({"line": ln, "severity": "warning", "message": "'{' without a closing '}' (it will be shown as plain text)."})

	var re := RegEx.new()
	re.compile("\\[(/?)([A-Za-z_]+)(?:[= ][^\\]]*)?\\]")
	var stack: Array[String] = []
	for m in re.search_all(text):
		var closing := m.get_string(1) == "/"
		var tag := m.get_string(2).to_lower()
		if tag in _SINGLE_TAGS:
			continue
		if not tag in _PAIRED_TAGS:
			var near := closest(tag, _PAIRED_TAGS)
			diag.append({"line": ln, "severity": "info", "message": "Unknown BBCode tag [%s]: it will show up as plain text.%s" % [tag, " Did you mean [%s]?" % near if near != "" else ""]})
			continue
		if not closing:
			stack.append(tag)
		elif stack.is_empty() or stack.back() != tag:
			diag.append({"line": ln, "severity": "warning", "message": "[/%s] does not match an open tag." % tag})
		else:
			stack.pop_back()
	for open_tag in stack:
		diag.append({"line": ln, "severity": "warning", "message": "[%s] is never closed." % open_tag})
