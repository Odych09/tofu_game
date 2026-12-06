@tool
extends RefCounted

const CATEGORIES := [["flow", "Flow"], ["dialogue", "Dialogue"], ["logic", "Logic"], ["stage", "Stage & effects"], ["audio", "Audio"]]

const SIDE_VALUES := ["", "left", "center", "right"]
const SIDE_LABELS := ["(character's default)", "Left", "Centre", "Right"]

const TYPES := {
	"say": {"title": "Dialogue", "cat": "dialogue", "icon": "Label", "tip": "A line of dialogue, with optional mood, voice and timing.", "fields": [
		{"k": "speaker", "label": "Speaker", "kind": "line", "hint": "(narrator)", "speakers": true},
		{"k": "mood", "label": "Mood", "kind": "line", "hint": "portrait mood", "moods": true},
		{"k": "text", "label": "", "kind": "text"},
		{"k": "side", "label": "Side", "kind": "enum", "values": SIDE_VALUES, "labels": SIDE_LABELS, "adv": true},
		{"k": "voice_mode", "label": "Voice", "kind": "enum", "values": ["", "blip", "clip", "none"], "labels": ["(character's default)", "Beeps", "Voice clip", "Silent"], "adv": true},
		{"k": "clip", "label": "Clip", "kind": "line", "hint": "file name in the voice folder", "adv": true},
		{"k": "auto", "label": "Auto (s)", "kind": "optnum", "adv": true},
		{"k": "speed", "label": "Speed x", "kind": "optnum", "adv": true},
		{"k": "pitch", "label": "Pitch x", "kind": "optnum", "adv": true},
		{"k": "shake", "label": "Shake", "kind": "optnum", "adv": true},
		{"k": "sfx", "label": "Sound", "kind": "line", "adv": true},
		{"k": "noprefix", "label": "No prefix", "kind": "bool", "adv": true},
	]},
	"choice": {"title": "Choice", "cat": "dialogue", "icon": "Tree", "tip": "Ask the player something. Every option has its own exit.", "fields": [
		{"k": "speaker", "label": "Speaker", "kind": "line", "hint": "(narrator)", "speakers": true},
		{"k": "text", "label": "", "kind": "text"},
	]},
	"random": {"title": "Random branch", "cat": "logic", "icon": "RandomNumberGenerator", "tip": "Continue along one of its exits, chosen at random.", "fields": []},
	"if": {"title": "Condition", "cat": "logic", "icon": "Help", "tip": "Go one way when the condition is true, the other when it is false.", "fields": [
		{"k": "condition", "label": "If", "kind": "condition", "hint": "gold >= 5   or   has_key and not angry"},
	]},
	"set": {"title": "Set variable", "cat": "logic", "icon": "Variant", "tip": "Change a story variable.", "fields": [
		{"k": "var", "label": "Name", "kind": "line"},
		{"k": "op", "label": "", "kind": "enum", "values": ["=", "+=", "-=", "*=", "/="], "labels": ["set to", "add", "subtract", "multiply by", "divide by"]},
		{"k": "value", "label": "Value", "kind": "value", "hint": "5, true or \"text\""},
	]},
	"calc": {"title": "Calculate", "cat": "logic", "icon": "Expression", "tip": "Store the result of an expression in a variable.", "fields": [
		{"k": "var", "label": "Name", "kind": "line"},
		{"k": "expr", "label": "=", "kind": "line", "hint": "gold * 2 + bonus"},
	]},
	"event": {"title": "Event", "cat": "logic", "icon": "Signals", "tip": "Run your game code (DialFox.register_command).", "fields": [
		{"k": "name", "label": "Event", "kind": "line", "hint": "open_door"},
		{"k": "args", "label": "Args", "kind": "args", "hint": "space separated"},
	]},
	"wait": {"title": "Wait", "cat": "flow", "icon": "Timer", "tip": "Pause the dialogue.", "fields": [
		{"k": "time", "label": "Seconds", "kind": "float"},
	]},
	"label": {"title": "Label", "cat": "flow", "icon": "Bookmark", "tip": "A named place other parts can jump to.", "fields": [
		{"k": "name", "label": "Name", "kind": "line"},
	]},
	"jump": {"title": "Jump", "cat": "flow", "icon": "ArrowRight", "tip": "Continue somewhere else (wire it to any node).", "fields": []},
	"end": {"title": "End", "cat": "flow", "icon": "Stop", "tip": "Stop the dialogue.", "fields": []},
	"show": {"title": "Show character", "cat": "stage", "icon": "Sprite2D", "tip": "Put a character on the stage.", "fields": [
		{"k": "name", "label": "Character", "kind": "line", "speakers": true},
		{"k": "pos", "label": "Position", "kind": "enum", "values": SIDE_VALUES, "labels": SIDE_LABELS},
		{"k": "mood", "label": "Mood", "kind": "line", "moods": true},
	]},
	"hide": {"title": "Hide character", "cat": "stage", "icon": "GuiVisibilityHidden", "tip": "Take a character off the stage.", "fields": [
		{"k": "name", "label": "Character", "kind": "line", "speakers": true},
	]},
	"bg": {"title": "Background", "cat": "stage", "icon": "Image", "tip": "Change the background picture ('none' removes it).", "fields": [
		{"k": "path", "label": "Image", "kind": "line", "hint": "name or res:// path"},
		{"k": "time", "label": "Fade (s)", "kind": "float"},
	]},
	"fade": {"title": "Fade", "cat": "stage", "icon": "ColorRect", "tip": "Fade the screen to a colour or back.", "fields": [
		{"k": "to", "label": "Fade out", "kind": "bool"},
		{"k": "color", "label": "Colour", "kind": "line"},
		{"k": "time", "label": "Seconds", "kind": "float"},
	]},
	"shake": {"title": "Screen shake", "cat": "stage", "icon": "Camera2D", "tip": "Shake the screen.", "fields": [
		{"k": "amp", "label": "Amount", "kind": "float"},
		{"k": "time", "label": "Seconds", "kind": "float"},
	]},
	"flash": {"title": "Flash", "cat": "stage", "icon": "Light2D", "tip": "A quick white flash.", "fields": []},
	"theme": {"title": "Change theme", "cat": "stage", "icon": "Theme", "tip": "Switch to another dialogue theme.", "fields": [
		{"k": "name", "label": "Theme", "kind": "line", "hint": "undertale"},
	]},
	"clear": {"title": "Clear page", "cat": "stage", "icon": "Clear", "tip": "Empty the page (novel layout).", "fields": []},
	"music": {"title": "Music", "cat": "audio", "icon": "AudioStreamPlayer", "tip": "Play music ('stop' stops it).", "fields": [
		{"k": "name", "label": "Track", "kind": "line", "hint": "name or stop"},
	]},
	"play_sfx": {"title": "Sound effect", "cat": "audio", "icon": "AudioStreamPlayer2D", "tip": "Play a sound.", "fields": [
		{"k": "name", "label": "Sound", "kind": "line"},
	]},
	"speaker_set": {"title": "Set speaker", "cat": "dialogue", "icon": "Edit", "tip": "'@speaker': the following lines have no name unless they write one.", "fields": [
		{"k": "name", "label": "Speaker", "kind": "line", "speakers": true},
	]},
	"raw": {"title": "Custom line", "cat": "flow", "icon": "NodeWarning", "tip": "A line this editor does not understand. It is kept exactly as written.", "fields": [
		{"k": "text", "label": "", "kind": "readonly"},
	]},
}

const MENU_ORDER := ["say", "choice", "speaker_set", "if", "random", "set", "calc", "event", "label", "jump", "wait", "end",
	"show", "hide", "bg", "fade", "shake", "flash", "theme", "clear", "music", "play_sfx"]


static func has_type(t: String) -> bool:
	return TYPES.has(t)


static func title(t: String) -> String:
	return String((TYPES.get(t, {}) as Dictionary).get("title", t))


static func category(t: String) -> String:
	return String((TYPES.get(t, {}) as Dictionary).get("cat", "flow"))


static func fields(t: String) -> Array:
	return (TYPES.get(t, {}) as Dictionary).get("fields", [])


static func default_data(t: String) -> Dictionary:
	match t:
		"say": return {"speaker": "", "text": "", "explicit": true}
		"choice": return {"speaker": "", "text": "", "options": [{"text": "Option 1", "goto": ""}, {"text": "Option 2", "goto": ""}]}
		"random": return {"targets": ["", ""]}
		"if": return {"var": "", "op": "truthy", "value": true, "goto": ""}
		"set": return {"var": "", "op": "=", "value": 0}
		"calc": return {"var": "", "expr": ""}
		"event": return {"name": "", "args": []}
		"wait": return {"time": 1.0}
		"label": return {"name": ""}
		"jump": return {"to": ""}
		"show": return {"name": "", "pos": "", "mood": ""}
		"hide": return {"name": ""}
		"bg": return {"path": "none", "time": 0.5}
		"fade": return {"to": true, "color": "black", "time": 0.6}
		"shake": return {"amp": 8.0, "time": 0.4}
		"theme": return {"name": ""}
		"music": return {"name": ""}
		"play_sfx": return {"name": ""}
		"speaker_set": return {"name": ""}
	return {}


static func search_text(n: Dictionary) -> String:
	return (title(String(n["type"])) + " " + JSON.stringify(n["data"])).to_lower()
