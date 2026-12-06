@tool
extends VBoxContainer

const Style := preload("ds_style.gd")

const PAGES := {
"Quick start": """[b]Install[/b]
Copy the folder `addons/dialfox` into your project's `addons` folder, then enable it in Project > Project Settings > Plugins. A DialFox tab appears next to 2D / 3D / Script, and an Autoload called `DialFox` is added (an existing Autoload of that name is never touched).

[b]1. Write a dialogue[/b]
DialFox tab > Dialogues > New dialogue, pick a template and save it as `res://dialogue/intro.dlg`.
```
Fenn (happy): Welcome! This is a simple dialogue example.
Mr Dialogue: A line starts with a speaker name.
? What would you like to try?
- Continue => next
- Finish => end

~ next
Fenn: The selected option jumps to this label.
```
Press F5 (or Play) to try it in the live preview. Press Graph to see the same dialogue as boxes and wires.

[b]2. Start it from your game[/b]
```
extends Node2D

func _ready() -> void:
	DialFox.start("res://dialogue/intro.dlg")
	await DialFox.dialogue_finished
	print("conversation over")
```

[b]3. Talk to a character on touch or key press[/b]
Add a `DialogueTrigger` node as a child of an `Area2D`, point its `dialogue` at your `.dlg`, put your player in the group `player`, and set `interact_action` (for example `ui_accept`) to require a key press. Leave it empty to start when the player walks in.

[b]4. Freeze the player while talking[/b]
```
DialFox.dialogue_started.connect(func(): player.set_physics_process(false))
DialFox.dialogue_finished.connect(func(): player.set_physics_process(true))
```
Or set `DialFox.pause_game = true` to pause the whole tree.

[b]5. Choose a look[/b]
Themes page: pick a preset (Undertale, Visual Novel, RPG...) and tweak it. Make it the default in Settings > Default theme.""",

"Writing dialogue": """A dialogue is a plain text file (`.dlg`). One line is one thing that happens.
```
# a comment
Fenn (happy): Hi! I'm [bounce]Fenn[/bounce].
Mr Dialogue: You can change mood with parentheses.
Fenn: If the speaker name is omitted, the previous speaker continues.
Mr Dialogue (thinking, right): A speaker can also be placed on the right.
```
[b]Name (tags): text[/b]
The name picks a character (see Characters). In the brackets: a [b]mood[/b] (any unknown word, e.g. `happy`), a side (`left`, `right`, `center`), voice (`blip`, `voice=clip_name`, `silent`) and timing (`auto=2`, `speed=0.5`, `pitch=1.3`, `shake=6`, `sfx=boom`). `noprefix` skips the theme's text prefix.

[b]Inline commands[/b] go inside the text:
```
Well...{wait 0.5} {speed 0.4}slowly{speed} {pause} {shake 6} {flash} {mood sad} {sfx boom} {pitch 1.5}
```
`{$name}` prints a variable, `{=gold * 2}` prints a calculation, `\\n` is a new line, `\\:` is a colon that is not a speaker separator.

[b]Text effects[/b]: `[bounce] [shiver] [jelly] [swing] [glitch] [flicker] [pop]` and Godot's `[wave] [shake] [tornado] [rainbow] [fade] [pulse] [color=red] [b] [i] [u]`.

[b]Auto-complete[/b]\nA list pops up as you type: speaker names at the start of a line, moods after `(`, `@commands` with their arguments, `{inline commands}`, `[effects]` (the closing tag is added for you), labels after `=>`, and variables in `{$ }` and `@if`. Tab or Enter accepts, Esc closes, Ctrl+Space opens it by hand. A one-line hint above the caret shows what the command expects, and a misspelled command is flagged with a "did you mean" in Problems. Switch the popup off with the project setting `dialfox/auto_complete`. To add your own commands or effects to it, edit `editor/dialogue_completion_data.gd`: one line per entry.\n\n[b]Writing tips[/b]
• Keep each file about one scene or one character.
• Name labels after what happens: `~ ask_about_key`, not `~ a2`.
• Use Problems (bottom panel) as you type: clicking a problem jumps to the line.""",

"Choices & variables": """```
~ start
? Want to see a trick?
- Yes! => yes
- No => end
- Secret option => secret @if gold >= 5

~ yes
@set tricks += 1            # = += -= *= /=
@calc total = tricks * 10   # any expression
@if tricks >= 2 => enough   # jump when true
@if has_key and not angry => open
@random good bad ugly       # jump to one of them
=> end                      # jump (or stop)
```
• A blank line ends a choice block. An option with `@if condition` is only shown when the condition is true.
• `@if` understands `== != >= <= > <`, a bare variable, and expressions with `and or not ( )`.
• A variable that was never set counts as 0 inside expressions, so `not asked_about_tower` is true the first time.
• Variables live in `DialFox.variables`. Starting values: Settings > Starting variables.

[b]Reading and writing variables from your game[/b]
```
DialFox.variables["gold"] = player.gold      # before the conversation
await DialFox.dialogue_finished
player.gold = DialFox.variables.get("gold", player.gold)   # after it
DialFox.save_state()                          # into user://dialogue_state.json
DialFox.load_state()
```""",

"Events & effects": """[b]@event[/b] runs [i]your[/i] code at that moment.
```
@event give_item potion 2
```
```
# in your game
DialFox.register_command("give_item", func(args: Array):
	inventory.add(args[0], int(args[1])))

# a handler may wait: the dialogue pauses until it finishes
DialFox.register_command("cutscene", func(args: Array):
	await $AnimationPlayer.animation_finished)
```
Or listen to everything: `DialFox.command.connect(func(cmd, args): ...)`.

[b]Built-in effects[/b]
```
@shake 10 0.5           # amount, seconds
@flash
@fade black 1.0         # @unfade 1.0 brings it back
@bg night_room 0.8      # name from the backgrounds folder, or a res:// path; @bg none
@music town             # @music stop
@sfx door
@wait 1.5
@theme undertale        # change the look mid-dialogue
@show Fenn left happy  # visual novel stage
@show mr_dialogue right neutral
@hide mr_dialogue
```
Folders for music, sound and backgrounds are set in Settings.""",

"Graph mode": """Graph mode shows the same dialogue as nodes and wires. Switch with the Text / Graph buttons above the editor (Ctrl+E). [b]It is the same data and the same runtime[/b]: the graph is just another way to edit the `.dlg` file.

[b]Working in the graph[/b]
• Right-click the canvas to add a node, or drag a wire out of a port and let go to add a node that is already connected.
• With one node selected, Add node in the toolbar inserts the new node right behind it.
• Del deletes, Ctrl+C / Ctrl+V / Ctrl+D copy, paste and duplicate. Ctrl+Z / Ctrl+Y undo and redo.
• An unconnected exit means the dialogue ends there. Condition nodes have True and False exits.
• Warnings (not connected to Start, empty condition...) appear on the node and in Problems.

[b]What happens to your text[/b]
• Opening a file in the graph changes nothing. Neither does moving around.
• Statements you did not touch are written back [i]exactly[/i] as you wrote them, with their comments.
• Lines DialFox does not understand appear as Custom line nodes and are kept as written.
• Changes you make are written in a standard form. If rewiring means a line no longer follows the one before it, DialFox adds a `=> label` jump (and a `~ node_12` label where needed) so the text always means what the graph shows.
• Before replacing your text, DialFox re-reads what it wrote and compares it with the graph. If they ever disagree, your text is left alone and you are told why.
• Node positions are saved as a comment at the end of the file (`#@dialfox-graph ...`). The game ignores it. Delete the line to forget the layout.

[b]Limits[/b]
• Switching back and forth can add Jump and Label nodes that make the flow explicit.
• Undo history is per graph session; saving reloads the graph and starts a new history.
• Text mode is always one click away and Ctrl+Z there undoes a whole graph-to-text conversion.""",

"Themes & characters": """[b]Characters[/b]
A character is a resource with a name, colour, voice and a portrait per mood. In a dialogue, `Fenn (happy): Hi!` shows the `happy` picture; add `happy_talk` for a mouth-open frame while talking. The bundled examples use only Fenn and Mr Dialogue so you can focus on the syntax. Import several pictures at once; moods are named from the file names. Characters in the folders listed in Settings are registered automatically. Names without a resource get a colour and voice made up for them.

[b]Themes[/b]
A theme decides everything about the look: layout (box, visual novel, novel page, speech bubble), colours, fonts, name tag, portrait, choices, animation. Start from a preset and change what you need; Show all settings reveals the rest.
• default for everything: Settings > Default theme
• per script: the `style` slot of a DialogueScript resource
• inside a dialogue: `@theme undertale`
• from code: `DialFox.set_style_by_name("deltarune")` or `DialFox.set_style(my_theme)`

[b]Fonts[/b]: the bundled pixel font is sharpest at sizes 20 / 30 / 40 / 50 with Pixel perfect on. For an exact Undertale or Deltarune look, use a font you have the rights to and set it as Your own font.

[b]Speech bubbles[/b] follow a node: `DialFox.register_target("fenn", $Fenn)`. Use `mr_dialogue` for the second example character.""",

"Troubleshooting": """[b]Nothing happens when I call DialFox.start()[/b]
Check that the Autoload exists (Settings page shows its status) and that the path is right. Output shows warnings if a file is missing.

[b]A character has no colour / portrait[/b]
The name in the dialogue must match the character's name or id (case does not matter). Put the character file in a folder listed in Settings > Character folders, or call `DialFox.register_speaker()`.

[b]An option never appears[/b]
Its `@if` condition is false. Look at the Variables panel while the preview runs. Unset variables count as 0.

[b]My .dlg has a "# #@dialfox-graph" line at the end[/b]
That is the graph layout. It is a comment and safe to delete.

[b]Fonts look blurry[/b]
Turn on Pixel perfect and use sizes 20 / 30 / 40 / 50 with the pixel font.

[b]Removing the addon[/b]
Disable it in Plugins (this removes the Autoload only if DialFox added it), then delete `addons/dialfox`. Your `.dlg` files, characters and themes stay in your own folders and keep working with any text editor.

[b]Shortcuts[/b]: Ctrl+N new · Ctrl+S save · Ctrl+E Text/Graph · Ctrl+F find · Ctrl+H replace · Ctrl+G go to line · Ctrl+/ comment · Ctrl+Space auto-complete · F5 play""",
}

static var _tick_re: RegEx


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(tabs)
	for title in PAGES:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, int(20 * Style.scale()))
		scroll.add_child(margin)
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.selection_enabled = true
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.text = _render(String(PAGES[title]))
		margin.add_child(rt)


static func _render(src: String) -> String:
	if _tick_re == null:
		_tick_re = RegEx.new()
		_tick_re.compile("`([^`\\n]+)`")
	var parts: PackedStringArray = src.split("```")
	var out := ""
	for i in parts.size():
		var seg: String = parts[i]
		if i % 2 == 1:
			out += "[code]" + seg.strip_edges(true, true).replace("[", "[lb]") + "[/code]"
		else:
			var rebuilt := ""
			var last := 0
			for m in _tick_re.search_all(seg):
				rebuilt += seg.substr(last, m.get_start() - last)
				rebuilt += "[code]" + m.get_string(1).replace("[", "[lb]") + "[/code]"
				last = m.get_end()
			rebuilt += seg.substr(last)
			out += rebuilt
	return out
