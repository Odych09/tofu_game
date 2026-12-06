@tool
extends RefCounted

const LIST: Array[Dictionary] = [
	{"title": "Blank", "genre": "General",
	"desc": "A clean starting point with one Fenn line.",
	"text": "# Start writing your dialogue here.\nFenn (happy): Hello!\n"},

	{"title": "Tutorial: the basics", "genre": "Getting started",
	"desc": "Fenn and Mr Dialogue introduce the dialogue format and the main features.",
	"file": "tutorial.dlg"},

	{"title": "Basic lines", "genre": "Basics",
	"desc": "Speaker names, moods, pauses, BBCode, and text effects.",
	"file": "example.dlg"},

	{"title": "Choices and labels", "genre": "Flow",
	"desc": "A short, direct example of branching dialogue.",
	"file": "branching_demo.dlg"},

	{"title": "Variables and conditions", "genre": "Logic",
	"desc": "Set a variable, change it, display it, and check a condition.",
	"file": "rpg_demo.dlg"},

	{"title": "Text effects", "genre": "Presentation",
	"desc": "Try the built-in animated text effects.",
	"file": "deltarune_demo.dlg"},

	{"title": "Game events", "genre": "Integration",
	"desc": "See how @event sends a command to your game.",
	"file": "terminal_demo.dlg"},

	{"title": "Visual novel stage", "genre": "Layouts",
	"desc": "Place Fenn and Mr Dialogue on a stage and change the background.",
	"file": "visual_novel_demo.dlg"},

	{"title": "Speech bubbles", "genre": "Layouts",
	"desc": "See speech bubbles follow registered character targets.",
	"file": "bubble_demo.dlg"},

	{"title": "Novel layout", "genre": "Layouts",
	"desc": "Display dialogue as page-style text.",
	"file": "novel_demo.dlg"},

	{"title": "Undertale theme", "genre": "Themes",
	"desc": "Try the Undertale-style layout and choice cursor.",
	"file": "undertale_demo.dlg"},
]
