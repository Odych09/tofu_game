@tool
extends SyntaxHighlighter

var c_text := Color(0.85, 0.85, 0.85)
var c_comment := Color(0.45, 0.5, 0.55)
var c_speaker := Color(0.45, 0.8, 1.0)
var c_tags := Color(0.95, 0.8, 0.4)
var c_label := Color(0.5, 0.9, 0.6)
var c_jump := Color(1.0, 0.55, 0.45)
var c_choice := Color(1.0, 0.45, 0.65)
var c_command := Color(1.0, 0.5, 0.5)
var c_var := Color(0.65, 0.9, 1.0)
var c_inline := Color(0.9, 0.75, 1.0)
var c_bbcode := Color(1.0, 0.8, 0.5)
var c_escape := Color(0.8, 0.8, 0.5)
var c_number := Color(0.7, 1.0, 0.8)

var _number_re: RegEx


func _init() -> void:
	_number_re = RegEx.new()
	_number_re.compile("(?<![A-Za-z_])-?\\d+(\\.\\d+)?")


func refresh_colors() -> void:
	var es := EditorInterface.get_editor_settings()
	c_text = _setting(es, "text_color", c_text)
	c_comment = _setting(es, "comment_color", c_comment)
	c_speaker = _setting(es, "user_type_color", c_speaker)
	c_tags = _setting(es, "string_color", c_tags)
	c_label = _setting(es, "control_flow_keyword_color", c_label)
	c_jump = _setting(es, "control_flow_keyword_color", c_jump)
	c_choice = _setting(es, "keyword_color", c_choice)
	c_command = _setting(es, "keyword_color", c_command)
	c_var = _setting(es, "member_variable_color", c_var)
	c_inline = _setting(es, "function_color", c_inline)
	c_bbcode = _setting(es, "symbol_color", c_bbcode)
	c_escape = _setting(es, "number_color", c_escape)
	c_number = _setting(es, "number_color", c_number)
	clear_highlighting_cache()


func _setting(es: EditorSettings, key: String, fallback: Color) -> Color:
	var full := "text_editor/theme/highlighting/" + key
	if es.has_setting(full):
		var v: Variant = es.get_setting(full)
		if v is Color:
			return v
	return fallback


func _get_line_syntax_highlighting(line: int) -> Dictionary:
	var raw := get_text_edit().get_line(line)
	var out := {0: {"color": c_text}}
	var s := raw.strip_edges()
	if s == "":
		return out
	var lead := raw.length() - raw.lstrip(" \t").length()
	var total := raw.length()

	if s.begins_with("#") or s.begins_with("//"):
		out[lead] = {"color": c_comment}
	elif s.begins_with("~"):
		out[lead] = {"color": c_label}
	elif s.begins_with("=>"):
		out[lead] = {"color": c_jump}
		out[lead + 2] = {"color": c_label}
	elif s.begins_with("?"):
		out[lead] = {"color": c_choice}
		out[lead + 1] = {"color": c_text}
		_inline(out, s.substr(1), lead + 1, c_text, total)
	elif s.begins_with("- "):
		out[lead] = {"color": c_choice}
		out[lead + 2] = {"color": c_text}
		var arrow := s.rfind("=>")
		var body_end := arrow if arrow != -1 else s.length()
		_inline(out, s.substr(2, body_end - 2), lead + 2, c_text, total)
		if arrow != -1:
			out[lead + arrow] = {"color": c_jump}
			if lead + arrow + 2 < total:
				out[lead + arrow + 2] = {"color": c_label}
	elif s.begins_with("@"):
		_command(out, s, lead, total)
	else:
		_say(out, s, lead, total)
	return out


func _command(out: Dictionary, s: String, lead: int, total: int) -> void:
	out[lead] = {"color": c_command}
	var name_end := s.find(" ")
	if name_end == -1:
		return
	out[lead + name_end] = {"color": c_text}
	var arrow := s.rfind("=>")
	var args_end := arrow if arrow != -1 else s.length()
	var args := s.substr(name_end, args_end - name_end)
	for m in _number_re.search_all(args):
		out[lead + name_end + m.get_start()] = {"color": c_number}
		var e := lead + name_end + m.get_end()
		if e < total:
			out[e] = {"color": c_text}
	if arrow != -1:
		out[lead + arrow] = {"color": c_jump}
		if lead + arrow + 2 < total:
			out[lead + arrow + 2] = {"color": c_label}


func _say(out: Dictionary, s: String, lead: int, total: int) -> void:
	var m := DialogueParser.match_speaker(s)
	if m == null:
		_inline(out, s, lead, c_text, total)
		return
	out[lead + m.get_start(1)] = {"color": c_speaker}
	var cursor := m.get_end(1)
	out[lead + cursor] = {"color": c_text}
	if m.get_string(2) != "":
		var po := s.find("(", cursor)
		var pc := s.find(")", po)
		if po != -1 and pc != -1:
			out[lead + po] = {"color": c_tags}
			out[lead + pc + 1] = {"color": c_text}
	var ts := m.get_start(3)
	if ts < s.length():
		_inline(out, s.substr(ts), lead + ts, c_text, total)


func _inline(out: Dictionary, text: String, offset: int, base: Color, total: int) -> void:
	var i := 0
	var n := text.length()
	while i < n:
		var ch := text[i]
		var end := -1
		var color := base
		if ch == "{":
			var j := text.find("}", i)
			if j != -1:
				var inner := text.substr(i + 1, j - i - 1).strip_edges()
				if inner != "":
					color = c_var if inner.begins_with("$") else c_inline
					end = j + 1
		elif ch == "[":
			var j := text.find("]", i)
			if j != -1:
				color = c_bbcode
				end = j + 1
		elif ch == "\\" and i + 1 < n and (text[i + 1] == "n" or text[i + 1] == ":"):
			color = c_escape
			end = i + 2
		if end == -1:
			i += 1
			continue
		out[offset + i] = {"color": color}
		if offset + end < total:
			out[offset + end] = {"color": base}
		i = end
