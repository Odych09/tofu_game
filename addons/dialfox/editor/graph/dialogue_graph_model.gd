@tool
class_name DialogueGraphModel
extends RefCounted

# The graph is a view over the .dlg text, not a separate file format. Each node keeps the exact
# source lines it came from ("raw") and any comments or blank lines before it ("lead"), and an
# unmodified model returns the original text from to_text(), so opening a file in the graph
# editor never reformats it. Node positions are stored in one trailing "#@dialfox-graph {json}"
# comment line, which the runtime parser ignores like any other comment.

const START_ID := 0
const META_PREFIX := "#@dialfox-graph "
const FLOW_TYPES: Array[String] = ["say", "set", "calc", "event", "wait", "show", "hide", "bg", "fade", "music",
	"play_sfx", "shake", "flash", "theme", "clear", "label", "speaker_set", "raw"]
const TRANSPARENT_TYPES: Array[String] = ["jump", "label", "speaker_set"]

var nodes: Dictionary = {}
var order: Array[int] = []
var start_out: int = -1
var start_pos: Vector2 = Vector2(-320, 0)
var tail: Array = []
var original: String = ""
var modified: bool = false
var next_id: int = 1


static func from_text(text: String) -> DialogueGraphModel:
	var m := DialogueGraphModel.new()
	m.original = text
	var lines: Array = Array(text.replace("\r", "").split("\n"))
	var layout: Dictionary = {}
	for i in range(lines.size() - 1, -1, -1):
		if String(lines[i]).begins_with(META_PREFIX):
			var parsed: Variant = JSON.parse_string(String(lines[i]).substr(META_PREFIX.length()))
			if parsed is Dictionary:
				layout = parsed
			lines.remove_at(i)
			break

	var parsed_nodes: Array = DialogueParser.parse_document("\n".join(PackedStringArray(lines)))
	var ids: Array[int] = []
	var prev_end := -1
	for item in parsed_nodes:
		var pn: Dictionary = item
		var nid: int = m.next_id
		m.next_id += 1
		ids.append(nid)
		var first: int = int(pn["src_line"])
		var last: int = int(pn.get("src_end", first))
		var data: Dictionary = pn.duplicate(true)
		data.erase("src_line")
		data.erase("src_end")
		var type_name: String = String(data["type"])
		data.erase("type")
		m.nodes[nid] = {"id": nid, "type": type_name, "data": data,
			"lead": lines.slice(prev_end + 1, first), "raw": lines.slice(first, last + 1),
			"dirty": false, "out": [], "form": [], "pos": Vector2.ZERO, "has_pos": false, "src": first}
		prev_end = last
	m.tail = lines.slice(prev_end + 1)
	m.order = ids

	var labels: Dictionary = {}
	for nid in ids:
		var nd: Dictionary = m.nodes[nid]
		if String(nd["type"]) == "label":
			labels[String((nd["data"] as Dictionary)["name"])] = nid

	for k in ids.size():
		var nd: Dictionary = m.nodes[ids[k]]
		var nxt: int = ids[k + 1] if k + 1 < ids.size() else -1
		var type_name: String = String(nd["type"])
		var d: Dictionary = nd["data"]
		var outs: Array = []
		var forms: Array = []
		if FLOW_TYPES.has(type_name):
			outs = [nxt]
			forms = [["next"]]
		elif type_name == "jump":
			var r: Array = _resolve(String(d.get("to", "")), labels, nxt)
			outs = [r[0]]
			forms = [r[1]]
		elif type_name == "if":
			var r: Array = _resolve(String(d.get("goto", "")), labels, nxt)
			outs = [r[0], nxt]
			forms = [r[1], ["next"]]
		elif type_name == "random":
			for g in d.get("targets", []):
				var r: Array = _resolve(String(g), labels, nxt)
				outs.append(r[0])
				forms.append(r[1])
		elif type_name == "choice":
			for o in d.get("options", []):
				var r: Array = _resolve(String((o as Dictionary).get("goto", "")), labels, nxt)
				outs.append(r[0])
				forms.append(r[1])
		nd["out"] = outs
		nd["form"] = forms
	m.start_out = ids[0] if not ids.is_empty() else -1
	m._apply_layout(layout)
	return m


static func _resolve(goto_name: String, labels: Dictionary, nxt: int) -> Array:
	if goto_name == "end":
		return [-1, ["end"]]
	if labels.has(goto_name):
		return [int(labels[goto_name]), ["label", goto_name]]
	return [nxt, ["next"]]


func to_text(with_layout: bool = false) -> String:
	if not modified:
		if not with_layout:
			return original
		var meta_same: String = _layout_json(order)
		return _append_meta(_strip_meta(original), meta_same) if meta_same != "" else original
	_drop_dangling_edges()
	var seq: Array[int] = _sequence()
	var emitted: Dictionary = {}
	var text: String = _emit(seq, emitted)
	if not with_layout:
		return text
	var meta: String = _layout_json(seq, emitted)
	return _append_meta(text, meta) if meta != "" else text


func _drop_dangling_edges() -> void:
	if start_out != -1 and not nodes.has(start_out):
		start_out = -1
	for id in nodes:
		var outs: Array = nodes[id]["out"]
		for k in outs.size():
			if int(outs[k]) != -1 and not nodes.has(int(outs[k])):
				outs[k] = -1


static func _strip_meta(text: String) -> String:
	var kept: Array = []
	for l in text.split("\n"):
		if not String(l).begins_with(META_PREFIX):
			kept.append(l)
	return "\n".join(PackedStringArray(kept))


static func _append_meta(text: String, meta: String) -> String:
	var lines: Array = Array(text.split("\n"))
	if not lines.is_empty() and String(lines[lines.size() - 1]).strip_edges() != "":
		lines.append("")
	lines.append(META_PREFIX + meta)
	return "\n".join(PackedStringArray(lines))


func _sequence() -> Array[int]:
	var seq: Array[int] = []
	var fresh: Array[int] = []
	for i in order:
		if (nodes[i]["raw"] as Array).is_empty():
			fresh.append(i)
		else:
			seq.append(i)
	for i in fresh:
		var pred := -1
		for j in seq:
			var nj: Dictionary = nodes[j]
			var oj: Array = nj["out"]
			if FLOW_TYPES.has(String(nj["type"])) and not oj.is_empty() and int(oj[0]) == i:
				pred = j
				break
		if pred == -1:
			seq.append(i)
		else:
			seq.insert(seq.find(pred) + 1, i)
	return seq


static func _q(v: Variant) -> String:
	if v is bool:
		return "true" if v else "false"
	if v is String:
		return "\"%s\"" % v
	return str(v)


func _emit(seq: Array[int], emitted: Dictionary) -> String:
	var pos: Dictionary = {}
	for k in seq.size():
		pos[seq[k]] = k
	var last_before: Dictionary = {}
	var cur := ""
	for i in seq:
		last_before[i] = cur
		var n: Dictionary = nodes[i]
		var d: Dictionary = n["data"]
		match String(n["type"]):
			"say", "choice": cur = String(d.get("speaker", ""))
			"speaker_set": cur = "" if String(d.get("name", "")) == "_" else String(d.get("name", ""))

	var label_last: Dictionary = {}
	for i in seq:
		var nn: Dictionary = nodes[i]
		if String(nn["type"]) == "label" and String((nn["data"] as Dictionary).get("name", "")) != "":
			label_last[String((nn["data"] as Dictionary)["name"])] = i
	var used: Dictionary = {}
	for i in seq:
		if String(nodes[i]["type"]) == "label":
			used[String((nodes[i]["data"] as Dictionary).get("name", ""))] = true
	var gen: Dictionary = {}
	for i in seq:
		var nm := "node_%d" % i
		while used.has(nm):
			nm += "_"
		used[nm] = true
		gen[i] = nm

	var natural := func(i: int) -> int:
		var k: int = pos[i]
		return seq[k + 1] if k + 1 < seq.size() else -1
	var usable := func(t: int) -> bool:
		var tn: Dictionary = nodes[t]
		var nm: String = String((tn["data"] as Dictionary).get("name", ""))
		return String(tn["type"]) == "label" and nm != "" and int(label_last.get(nm, -1)) == t
	var name_of := func(t: int) -> String:
		if t == -1:
			return "end"
		return String((nodes[t]["data"] as Dictionary)["name"]) if usable.call(t) else String(gen[t])

	var verbatim := func(i: int) -> bool:
		var n: Dictionary = nodes[i]
		if bool(n["dirty"]) or (n["raw"] as Array).is_empty():
			return false
		if String(n["type"]) == "raw":
			return true
		var outs: Array = n["out"]
		var forms: Array = n["form"]
		if forms.size() != outs.size():
			return false
		for k in outs.size():
			var t: int = int(outs[k])
			var f: Array = forms[k]
			var ok := false
			match String(f[0]):
				"end": ok = t == -1
				"label": ok = t != -1 and int(label_last.get(String(f[1]), -2)) == t
				_: ok = t == natural.call(i)
			if not ok:
				return false
		var d: Dictionary = n["data"]
		if String(n["type"]) == "choice" and String(last_before[i]) != String(d.get("speaker", "")):
			return false
		if String(n["type"]) == "say" and not bool(d.get("explicit", false)) and String(last_before[i]) != String(d.get("speaker", "")):
			return false
		return true

	var needs_label: Dictionary = {}
	var need := func(t: int) -> void:
		if t != -1 and not usable.call(t):
			needs_label[t] = true
	for i in seq:
		var n: Dictionary = nodes[i]
		if verbatim.call(i):
			continue
		var outs: Array = n["out"]
		for k in outs.size():
			var t: int = int(outs[k])
			var type_name := String(n["type"])
			if FLOW_TYPES.has(type_name) and k == 0:
				if t != natural.call(i):
					need.call(t)
			elif type_name == "if" and k == 1:
				if t != natural.call(i):
					need.call(t)
			else:
				need.call(t)
	for i in seq:
		var n: Dictionary = nodes[i]
		var outs: Array = n["out"]
		if outs.is_empty():
			continue
		var type_name := String(n["type"])
		if FLOW_TYPES.has(type_name) and int(outs[0]) != natural.call(i):
			need.call(int(outs[0]))
		elif type_name == "if" and int(outs[1]) != natural.call(i):
			need.call(int(outs[1]))
	if not seq.is_empty() and start_out != -1 and start_out != seq[0]:
		need.call(start_out)

	var out: Array = []
	var last := ""
	if not seq.is_empty():
		if start_out == -1:
			out.append("@end")
		elif start_out != seq[0]:
			out.append("=> " + String(name_of.call(start_out)))
	for i in seq:
		var n: Dictionary = nodes[i]
		var d: Dictionary = n["data"]
		var type_name := String(n["type"])
		out.append_array(n["lead"])
		if needs_label.has(i):
			out.append("~ " + String(gen[i]))
		var body: Array
		var core: Array = []
		if verbatim.call(i):
			body = (n["raw"] as Array).duplicate()
			core = body
			if type_name == "say" or type_name == "choice":
				last = String(d.get("speaker", ""))
			elif type_name == "speaker_set":
				last = "" if String(d.get("name", "")) == "_" else String(d.get("name", ""))
		else:
			body = []
			core = _canon(n, name_of)
			if type_name == "choice" and String(d.get("speaker", "")) != last:
				body.append("@speaker " + (String(d.get("speaker", "")) if String(d.get("speaker", "")) != "" else "_"))
			body.append_array(core)
			if type_name == "say" or type_name == "choice":
				last = String(d.get("speaker", ""))
			elif type_name == "speaker_set":
				last = "" if String(d.get("name", "")) == "_" else String(d.get("name", ""))
		out.append_array(body)
		var outs: Array = n["out"]
		if FLOW_TYPES.has(type_name) and not outs.is_empty():
			if int(outs[0]) != natural.call(i):
				out.append("=> " + String(name_of.call(int(outs[0]))))
		elif type_name == "if" and outs.size() > 1 and int(outs[1]) != natural.call(i):
			out.append("=> " + String(name_of.call(int(outs[1]))))
		emitted[i] = core
	out.append_array(tail)
	return "\n".join(PackedStringArray(out))


func _canon(n: Dictionary, name_of: Callable) -> Array:
	var d: Dictionary = n["data"]
	var o: Array = n["out"]
	var type_name := String(n["type"])
	match type_name:
		"say":
			var tags: Array = []
			if String(d.get("mood", "")) != "": tags.append(String(d["mood"]))
			if String(d.get("side", "")) != "": tags.append(String(d["side"]))
			match String(d.get("voice_mode", "")):
				"blip": tags.append("blip")
				"clip": tags.append("voice=%s" % String(d["clip"]) if String(d.get("clip", "")) != "" else "voice")
				"none": tags.append("silent")
			for key in ["auto", "speed", "pitch", "shake"]:
				if d.has(key):
					tags.append("%s=%s" % [key, str(d[key])])
			if String(d.get("sfx", "")) != "": tags.append("sfx=%s" % String(d["sfx"]))
			if bool(d.get("noprefix", false)): tags.append("noprefix")
			var who := String(d.get("speaker", ""))
			var tag_text := " (%s)" % ", ".join(PackedStringArray(tags)) if not tags.is_empty() else ""
			return ["%s%s: %s" % [who if who != "" else "_", tag_text, String(d.get("text", "")).replace("\n", "\\n")]]
		"choice":
			var lines: Array = ["? " + String(d.get("text", "")).replace("\n", "\\n")]
			var opts: Array = d.get("options", [])
			for k in opts.size():
				var od: Dictionary = opts[k]
				var cond := " @if " + String(od["cond"]) if String(od.get("cond", "")) != "" else ""
				lines.append("- %s => %s%s" % [String(od.get("text", "")), String(name_of.call(int(o[k]))), cond])
			return lines
		"label": return ["~ " + String(d.get("name", ""))]
		"jump": return ["=> " + String(name_of.call(int(o[0])))]
		"end": return ["@end"]
		"set": return ["@set %s %s %s" % [String(d.get("var", "")), String(d.get("op", "=")), _q(d.get("value", 0))]]
		"calc": return ["@calc %s = %s" % [String(d.get("var", "")), String(d.get("expr", ""))]]
		"if": return ["@if %s => %s" % [format_condition(d), String(name_of.call(int(o[0])))]]
		"random":
			var names: Array = []
			for t in o:
				names.append(String(name_of.call(int(t))))
			return ["@random " + " ".join(PackedStringArray(names))]
		"event":
			var parts: Array = [String(d.get("name", ""))]
			for a in d.get("args", []):
				parts.append(str(a))
			return ["@event " + " ".join(PackedStringArray(parts))]
		"wait": return ["@wait %s" % str(d.get("time", 0.0))]
		"show":
			var p: Array = ["@show"]
			for key in ["name", "pos", "mood"]:
				if String(d.get(key, "")) != "":
					p.append(String(d[key]))
			return [" ".join(PackedStringArray(p))]
		"hide": return ["@hide " + String(d.get("name", ""))]
		"bg": return ["@bg %s %s" % [String(d.get("path", "none")), str(d.get("time", 0.5))]]
		"fade":
			if bool(d.get("to", true)):
				return ["@fade %s %s" % [String(d.get("color", "black")), str(d.get("time", 0.6))]]
			return ["@unfade %s" % str(d.get("time", 0.6))]
		"music": return ["@music " + String(d.get("name", ""))]
		"play_sfx": return ["@sfx " + String(d.get("name", ""))]
		"shake": return ["@shake %s %s" % [str(d.get("amp", 8.0)), str(d.get("time", 0.4))]]
		"flash": return ["@flash"]
		"theme": return ["@theme " + String(d.get("name", ""))]
		"clear": return ["@clear"]
		"speaker_set": return ["@speaker " + String(d.get("name", ""))]
	return (n["raw"] as Array).duplicate()


static func format_condition(d: Dictionary) -> String:
	match String(d.get("op", "truthy")):
		"expr": return String(d.get("expr", ""))
		"truthy": return String(d.get("var", ""))
	return "%s %s %s" % [String(d.get("var", "")), String(d.get("op", "==")), _q(d.get("value", 0))]


static func _block_hash(type_name: String, lines: Array) -> int:
	return (type_name + "\n" + "\n".join(PackedStringArray(lines))).hash()


func _layout_json(seq: Array, emitted: Dictionary = {}) -> String:
	var entries: Array = []
	for k in seq.size():
		var n: Dictionary = nodes[seq[k]]
		if not bool(n["has_pos"]):
			continue
		var lines: Array = emitted.get(seq[k], n["raw"])
		var p: Vector2 = n["pos"]
		entries.append([k, _block_hash(String(n["type"]), lines), snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	if entries.is_empty():
		return ""
	return JSON.stringify({"v": 1, "start": [start_pos.x, start_pos.y], "nodes": entries}, "", false)


# Saved positions are matched by (index, block hash). If the file is edited by hand, a block that
# changed loses its position, and a block that only moved is found again by its hash alone.
func _apply_layout(layout: Dictionary) -> void:
	if layout.is_empty():
		return
	var st: Variant = layout.get("start")
	if st is Array and (st as Array).size() == 2:
		start_pos = Vector2(float((st as Array)[0]), float((st as Array)[1]))
	var by_index: Dictionary = {}
	var by_hash: Dictionary = {}
	for e in layout.get("nodes", []):
		if not (e is Array) or (e as Array).size() < 4:
			continue
		var arr: Array = e
		by_index["%d:%d" % [int(arr[0]), int(arr[1])]] = arr
		if not by_hash.has(int(arr[1])):
			by_hash[int(arr[1])] = []
		(by_hash[int(arr[1])] as Array).append(arr)
	var used: Dictionary = {}
	for k in order.size():
		var n: Dictionary = nodes[order[k]]
		var h: int = _block_hash(String(n["type"]), n["raw"])
		var hit: Variant = by_index.get("%d:%d" % [k, h])
		if hit == null and by_hash.has(h):
			for cand in by_hash[h]:
				var ca: Array = cand
				if not used.has("%d:%d" % [int(ca[0]), int(ca[1])]):
					hit = cand
					break
		if hit != null:
			var a: Array = hit
			used["%d:%d" % [int(a[0]), int(a[1])]] = true
			n["pos"] = Vector2(float(a[2]), float(a[3]))
			n["has_pos"] = true


static func port_count(type_name: String, data: Dictionary) -> int:
	if FLOW_TYPES.has(type_name) or type_name == "jump":
		return 1
	match type_name:
		"end": return 0
		"if": return 2
		"random": return (data.get("targets", []) as Array).size()
		"choice": return (data.get("options", []) as Array).size()
	return 0


func new_node(type_name: String, data: Dictionary, after: int = -2, at: Vector2 = Vector2.ZERO) -> int:
	var nid: int = next_id
	next_id += 1
	var outs: Array = []
	for k in port_count(type_name, data):
		outs.append(-1)
	nodes[nid] = {"id": nid, "type": type_name, "data": data, "lead": [], "raw": [], "dirty": true,
		"out": outs, "form": [], "pos": at, "has_pos": true, "src": -1}
	order.append(nid)
	modified = true
	if after == START_ID:
		if not outs.is_empty() and FLOW_TYPES.has(type_name):
			outs[0] = start_out
		start_out = nid
	elif after >= 1 and nodes.has(after):
		var a: Dictionary = nodes[after]
		var ao: Array = a["out"]
		if not outs.is_empty() and FLOW_TYPES.has(type_name) and not ao.is_empty() and FLOW_TYPES.has(String(a["type"])):
			outs[0] = ao[0]
			ao[0] = nid
			a["dirty"] = true
	return nid


func touch(id: int) -> void:
	if nodes.has(id):
		nodes[id]["dirty"] = true
		modified = true


func set_field(id: int, key: String, value: Variant) -> void:
	if nodes.has(id):
		(nodes[id]["data"] as Dictionary)[key] = value
		touch(id)


func remove_field(id: int, key: String) -> void:
	if nodes.has(id):
		(nodes[id]["data"] as Dictionary).erase(key)
		touch(id)


func connect_port(id: int, slot: int, target: int) -> void:
	modified = true
	if id == START_ID:
		start_out = target
	elif nodes.has(id) and slot >= 0 and slot < (nodes[id]["out"] as Array).size():
		(nodes[id]["out"] as Array)[slot] = target
		touch(id)


func delete_node(id: int) -> void:
	if not nodes.has(id):
		return
	var n: Dictionary = nodes[id]
	var outs: Array = n["out"]
	var heal := -1
	if FLOW_TYPES.has(String(n["type"])) and not outs.is_empty():
		heal = int(outs[0])
	if heal == id:
		heal = -1
	for other_id in nodes:
		var o: Dictionary = nodes[other_id]
		var oo: Array = o["out"]
		for k in oo.size():
			if int(oo[k]) == id:
				oo[k] = heal
				o["dirty"] = true
	if start_out == id:
		start_out = heal
	nodes.erase(id)
	order.erase(id)
	modified = true


func add_option(id: int) -> void:
	var n: Dictionary = nodes[id]
	var d: Dictionary = n["data"]
	match String(n["type"]):
		"choice":
			(d["options"] as Array).append({"text": "Option %d" % ((d["options"] as Array).size() + 1), "goto": ""})
		"random":
			(d["targets"] as Array).append("")
		_:
			return
	(n["out"] as Array).append(-1)
	n["form"] = []
	touch(id)


func remove_option(id: int, index: int) -> void:
	var n: Dictionary = nodes[id]
	var d: Dictionary = n["data"]
	var key := "options" if String(n["type"]) == "choice" else "targets"
	var arr: Array = d.get(key, [])
	if index < 0 or index >= arr.size():
		return
	arr.remove_at(index)
	(n["out"] as Array).remove_at(index)
	n["form"] = []
	touch(id)


func extract(ids: Array) -> Dictionary:
	var items: Array = []
	for id in ids:
		if not nodes.has(id):
			continue
		var n: Dictionary = nodes[id]
		var outs: Array = []
		for t in n["out"]:
			outs.append(int(t) if ids.has(int(t)) else -1)
		items.append({"id": id, "type": n["type"], "data": (n["data"] as Dictionary).duplicate(true), "out": outs, "pos": n["pos"]})
	return {"items": items}


func insert(blob: Dictionary, offset: Vector2) -> Array[int]:
	var mapping: Dictionary = {}
	var created: Array[int] = []
	for item in blob.get("items", []):
		var it: Dictionary = item
		var nid: int = new_node(String(it["type"]), (it["data"] as Dictionary).duplicate(true), -2, (it["pos"] as Vector2) + offset)
		mapping[int(it["id"])] = nid
		created.append(nid)
	for item in blob.get("items", []):
		var it: Dictionary = item
		var nd: Dictionary = nodes[mapping[int(it["id"])]]
		var outs: Array = it["out"]
		for k in outs.size():
			if int(outs[k]) != -1 and mapping.has(int(outs[k])) and k < (nd["out"] as Array).size():
				(nd["out"] as Array)[k] = mapping[int(outs[k])]
	return created


func snapshot() -> Dictionary:
	return {"nodes": nodes.duplicate(true), "order": order.duplicate(), "start_out": start_out, "start_pos": start_pos,
		"tail": tail.duplicate(), "original": original, "modified": modified, "next_id": next_id}


func restore(s: Dictionary) -> void:
	nodes = (s["nodes"] as Dictionary).duplicate(true)
	order.assign(s["order"])
	start_out = int(s["start_out"])
	start_pos = s["start_pos"]
	tail = (s["tail"] as Array).duplicate()
	original = String(s["original"])
	modified = bool(s["modified"])
	next_id = int(s["next_id"])


func reachable() -> Dictionary:
	var seen: Dictionary = {}
	var todo: Array = [start_out]
	while not todo.is_empty():
		var i: int = int(todo.pop_back())
		if i < 1 or seen.has(i) or not nodes.has(i):
			continue
		seen[i] = true
		for t in nodes[i]["out"]:
			todo.append(int(t))
	return seen


func validate(known_speakers: Dictionary = {}) -> Array:
	var issues: Array = []
	var reach: Dictionary = reachable()
	var names: Dictionary = {}
	for id in nodes:
		var n: Dictionary = nodes[id]
		var d: Dictionary = n["data"]
		var type_name := String(n["type"])
		if not reach.has(id):
			issues.append({"node": id, "severity": "warning", "message": "Not connected to Start: this part is never played."})
		match type_name:
			"label":
				var nm := String(d.get("name", "")).strip_edges()
				if nm == "":
					issues.append({"node": id, "severity": "error", "message": "A label needs a name."})
				elif names.has(nm):
					issues.append({"node": id, "severity": "warning", "message": "Another label is also called '%s'." % nm})
				names[nm] = true
			"say":
				if String(d.get("text", "")).strip_edges() == "":
					issues.append({"node": id, "severity": "warning", "message": "This line has no text."})
				var who := String(d.get("speaker", ""))
				if who != "" and not _speaker_name_ok(who):
					issues.append({"node": id, "severity": "error", "message": "'%s' cannot be written as a speaker name in a .dlg file (max 24 letters, digits, spaces, ' and -)." % who})
				elif who != "" and not known_speakers.is_empty() and not known_speakers.has(who.to_lower()):
					issues.append({"node": id, "severity": "info", "message": "No character called '%s' yet: a colour and voice are made up for it." % who})
			"choice":
				var opts: Array = d.get("options", [])
				if opts.is_empty():
					issues.append({"node": id, "severity": "error", "message": "A choice needs at least one option."})
				for o in opts:
					if String((o as Dictionary).get("text", "")).strip_edges() == "":
						issues.append({"node": id, "severity": "warning", "message": "An option has no text."})
						break
			"if":
				if format_condition(d).strip_edges() == "":
					issues.append({"node": id, "severity": "error", "message": "The condition is empty."})
			"random":
				if port_count(type_name, d) < 2:
					issues.append({"node": id, "severity": "info", "message": "A random branch needs at least two outputs to be random."})
			"set", "calc":
				if String(d.get("var", "")).strip_edges() == "":
					issues.append({"node": id, "severity": "error", "message": "The variable needs a name."})
			"event":
				if String(d.get("name", "")).strip_edges() == "":
					issues.append({"node": id, "severity": "error", "message": "The event needs a name."})
	return issues


static func _speaker_name_ok(who: String) -> bool:
	var m: RegExMatch = DialogueParser.match_speaker("%s: x" % who)
	return m != null and m.get_string(1).strip_edges() == who


# Walks both graphs from the start and compares what each statement does and where it leads.
# Returns "" when they behave the same, otherwise a short reason.
func equivalent_to(other: DialogueGraphModel) -> String:
	var todo: Array = [[_skip(self, start_out), _skip(other, other.start_out)]]
	var seen: Dictionary = {}
	while not todo.is_empty():
		var pair: Array = todo.pop_back()
		var x: int = int(pair[0])
		var y: int = int(pair[1])
		var key := "%d/%d" % [x, y]
		if seen.has(key):
			continue
		seen[key] = true
		if x < 0 or y < 0:
			if x != y:
				return "one side ends (or loops forever) where the other continues"
			continue
		var nx: Dictionary = nodes[x]
		var ny: Dictionary = other.nodes[y]
		if _canon_compare(nx) != _canon_compare(ny):
			return "a '%s' statement differs: %s  vs  %s" % [nx["type"], _canon_compare(nx), _canon_compare(ny)]
		var ox: Array = nx["out"]
		var oy: Array = ny["out"]
		if ox.size() != oy.size():
			return "a '%s' statement has a different number of exits" % nx["type"]
		for k in ox.size():
			todo.append([_skip(self, int(ox[k])), _skip(other, int(oy[k]))])
	return ""


# Labels, jumps and speaker changes do not change behaviour, so the comparison walks through them.
# A jump cycle returns -2 (not -1, which means "ended") so an endless loop is never mistaken for an end.
static func _skip(m: DialogueGraphModel, start: int) -> int:
	var i := start
	var guard: Dictionary = {}
	while i != -1 and m.nodes.has(i) and TRANSPARENT_TYPES.has(String(m.nodes[i]["type"])):
		if guard.has(i):
			return -2
		guard[i] = true
		i = int((m.nodes[i]["out"] as Array)[0])
	if i != -1 and m.nodes.has(i) and String(m.nodes[i]["type"]) == "end":
		return -1
	return i


static func _canon_compare(n: Dictionary) -> String:
	var d: Dictionary = (n["data"] as Dictionary).duplicate(true)
	for k in ["goto", "to", "targets", "explicit"]:
		d.erase(k)
	if String(n["type"]) == "choice":
		var opts: Array = []
		for o in n["data"].get("options", []):
			var od: Dictionary = (o as Dictionary).duplicate(true)
			od.erase("goto")
			opts.append(od)
		d["options"] = opts
	return String(n["type"]) + JSON.stringify(_norm(d), "", true)


static func _norm(v: Variant) -> Variant:
	if v is int:
		return float(v)
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(_norm(x))
		return out
	if v is Dictionary:
		var out: Dictionary = {}
		for k in v:
			out[k] = _norm(v[k])
		return out
	return v


# Re-parses generated text and compares it with this graph. DialogueGraphView.serialize() runs it
# on every save, so a bug in the text writer is reported instead of silently altering a dialogue.
func verify(text: String) -> String:
	return equivalent_to(DialogueGraphModel.from_text(text))


static func estimated_height(n: Dictionary) -> float:
	var d: Dictionary = n["data"]
	var ports: int = port_count(String(n["type"]), d)
	match String(n["type"]):
		"say": return 210.0
		"choice": return 130.0 + 34.0 * ports
		_: return 80.0 + 26.0 * maxi(ports, 1)


func auto_layout(all: bool = false) -> void:
	var depth: Dictionary = {}
	var queue: Array = []
	if start_out != -1:
		depth[start_out] = 1
		queue.append(start_out)
	while not queue.is_empty():
		var i: int = int(queue.pop_front())
		for t in nodes[i]["out"]:
			var ti: int = int(t)
			if ti > 0 and nodes.has(ti) and not depth.has(ti):
				depth[ti] = int(depth[i]) + 1
				queue.append(ti)
	var column_y: Dictionary = {}
	var max_depth := 1
	for d in depth.values():
		max_depth = maxi(max_depth, int(d))
	var loose_y := 0.0
	for id in order:
		var n: Dictionary = nodes[id]
		if bool(n["has_pos"]) and not all:
			continue
		var h: float = estimated_height(n)
		if depth.has(id):
			var col: int = int(depth[id])
			var y: float = float(column_y.get(col, 0.0))
			n["pos"] = Vector2(col * 330.0 - 60.0, y)
			column_y[col] = y + h + 40.0
		else:
			n["pos"] = Vector2((max_depth + 1) * 330.0 - 60.0, loose_y)
			loose_y += h + 40.0
		n["has_pos"] = true
	if all or start_pos == Vector2(-320, 0):
		start_pos = Vector2(-60.0, 0.0)
