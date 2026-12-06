@tool
extends RefCounted


const SIDES := ["left", "right", "center"]

const COLORS := ["red", "green", "blue", "yellow", "orange", "purple", "pink", "cyan", "white", "black", "gray"]

const AT_ARGS := {
	"speaker": ["speakers"],
	"set": ["variables"],
	"calc": ["variables"],
	"random": ["labels"],
	"show": ["speakers", "sides", "moods"],
	"hide": ["speakers"],
	"bg": ["backgrounds"],
	"fade": ["colors"],
	"music": ["music"],
	"sfx": ["sounds"],
	"theme": ["themes"],
}

const AT_REPEAT := ["random"]

const INLINE := {
	"wait": {"usage": "{wait seconds}   pause the text", "arg": true},
	"speed": {"usage": "{speed multiplier}   change the typing speed; {speed} resets it", "arg": true},
	"pause": {"usage": "{pause}   wait for a key press", "arg": false},
	"silent": {"usage": "{silent}   mute the voice blips from here", "arg": false},
	"/silent": {"usage": "{/silent}   turn the voice blips back on", "arg": false},
	"mood": {"usage": "{mood name}   switch the portrait mid-line", "arg": true, "args": ["moods"]},
	"shake": {"usage": "{shake amount}   shake the dialogue box", "arg": true},
	"flash": {"usage": "{flash}   flash the screen", "arg": false},
	"sfx": {"usage": "{sfx name}   play a sound", "arg": true, "args": ["sounds"]},
	"pitch": {"usage": "{pitch value}   change the voice pitch", "arg": true},
	"auto": {"usage": "{auto seconds}   continue by itself after a delay", "arg": true},
	"event": {"usage": "{event name args}   call your own handler", "arg": true},
}

const EFFECTS := {
	"bounce": "letters hop up and down",
	"shiver": "letters tremble",
	"jelly": "letters squash and stretch",
	"swing": "letters rock side to side",
	"glitch": "letters flicker and jump",
	"flicker": "letters blink",
	"pop": "letters pop in as they appear",
	"wave": "a gentle wave",
	"shake": "random jitter",
	"tornado": "letters circle around",
	"rainbow": "cycling colours",
	"fade": "text fades in and out",
	"pulse": "text pulses",
	"color": "[color=red]text[/color]",
	"b": "bold",
	"i": "italic",
	"u": "underline",
	"s": "strikethrough",
	"code": "monospace",
	"center": "centre the text",
}

const EFFECT_ARGS := {
	"color": "colors",
}

const LINE_TAGS := {
	"left": {"usage": "left   stand on the left side of the stage", "arg": false},
	"right": {"usage": "right   stand on the right side of the stage", "arg": false},
	"center": {"usage": "center   stand in the middle of the stage", "arg": false},
	"blip": {"usage": "blip   use the beep voice for this line", "arg": false},
	"voice": {"usage": "voice=clip_name   play a voice clip", "arg": true, "args": ["sounds"]},
	"silent": {"usage": "silent   no voice for this line", "arg": false},
	"auto": {"usage": "auto=seconds   continue by itself", "arg": true},
	"speed": {"usage": "speed=multiplier   typing speed", "arg": true},
	"pitch": {"usage": "pitch=value   voice pitch", "arg": true},
	"shake": {"usage": "shake=amount   shake the box", "arg": true},
	"sfx": {"usage": "sfx=name   play a sound", "arg": true, "args": ["sounds"]},
	"noprefix": {"usage": "noprefix   skip the theme's text prefix", "arg": false},
}

const SNIPPETS := [
	{
		"label": "choice",
		"detail": "a question with two options",
		"text": "? Question\n- Option A => label_a\n- Option B => label_b\n\n~ label_a\n\n~ label_b\n",
		"select": "Question",
	},
	{
		"label": "label",
		"detail": "a place to jump to",
		"text": "~ name\n",
		"select": "name",
	},
	{
		"label": "ifjump",
		"detail": "jump when a condition is true",
		"text": "@if variable >= 1 => label",
		"select": "variable",
	},
	{
		"label": "narrator",
		"detail": "a line with no speaker",
		"text": "_: ",
		"select": "",
	},
	{
		"label": "stage",
		"detail": "put a character on the stage",
		"text": "@show Name left happy\n",
		"select": "Name",
	},
]
