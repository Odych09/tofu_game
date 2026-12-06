<p align="center"><img src="assets/banners/dialfox_banner.png" alt="DialFox" width="100%"></p>

# DialFox

A dialogue addon for Godot 4. Write conversations as plain text or wire them up as a graph, pick a look for the
box (Undertale, Deltarune, visual novel, RPG, terminal, speech bubble and a few more), and start one from your
game with a single call.

Needs Godot 4.4 or newer. Made on 4.7.

## Install

1. Copy `addons/dialfox/` into your project's `addons/` folder.
2. Enable **DialFox** in Project > Project Settings > Plugins.
3. A **DialFox** tab appears next to 2D / 3D / Script, and a `DialFox` Autoload is added. If your project already
   has an Autoload with that name, it is left alone and a warning explains how to point it at this addon.
4. Open the tab, go to Home and open "Start here". The examples use two characters, Fenn and Mr Dialogue, and each
   file shows one feature.

To remove it, disable the plugin and delete `addons/dialfox/`. Your `.dlg` files, characters and themes live in
your own folders. Folder settings are normal Project Settings under `dialfox/`.

## A dialogue file

```
Fenn (happy): Welcome! This is a simple dialogue example.
Mr Dialogue: A line starts with a speaker name.
? What would you like to try?
- Continue => next
- Finish => end

~ next
Fenn: The selected option jumps to this label.
```

## Use it in a game

```gdscript
DialFox.start("res://dialogue/intro.dlg")
await DialFox.dialogue_finished

DialFox.register_command("give_item", func(args): inventory.add(args[0]))
DialFox.variables["gold"] = 10
```

## The editor

The **Home** page makes a new dialogue from a template and lists recent files and the examples. **Dialogues**
has a text mode (highlighting, auto-complete, diagnostics, an outline) and a graph mode, both with a live preview.
**Characters** sets a voice and a portrait per mood. **Themes** has the presets, basic and advanced settings and
readability checks. **Settings** holds folders, the default theme and starting variables. **Docs** is a short guide.

Graph mode edits the same `.dlg` file as text mode. Lines you did not touch, comments and unknown commands are
written back exactly as they were, and the new text is re-read and compared with the graph before it replaces yours.

## Themes

Ten presets ship in `resources/themes/`: Cartoon, Undertale, Deltarune, Soft, Visual Novel, Novel, Classic RPG,
Terminal, Parchment and Bubble. Cartoon also comes in six colours: Mint, Sunset, Berry, Ocean, Midnight and Cocoa.
Switch with `@theme name` inside a dialogue, or pick one on the Themes page.

## Adding your own suggestions

Auto-complete reads plain tables in `editor/dialogue_completion_data.gd`. Add a line and it shows up.

| Table | What it holds |
|---|---|
| `INLINE` | `{commands}` inside a line. `"arg": true` means a value follows; `"args": ["moods"]` lists what to suggest for it |
| `EFFECTS` | `[effects]`, each with a short description for the hint bar |
| `EFFECT_ARGS` | effects written as `[name=value]`, and which list the value comes from |
| `LINE_TAGS` | the tags in `Name (happy, left, auto=2): ...` |
| `AT_ARGS` | what each `@command` expects, in order. Command names and help text come from `DialogueParser.COMMAND_HELP` |
| `SNIPPETS` | blocks offered at the start of a line, with the text to highlight afterwards |
| `COLORS`, `SIDES` | the fixed value lists |

Lists you can use in `args`: `speakers`, `variables`, `labels`, `moods`, `sides`, `themes`, `backgrounds`, `music`,
`sounds`, `colors`. The matching logic is in `editor/dialogue_completer.gd`.

## License

MIT: see `LICENSE`. The Gorditas font keeps its own license, see `THIRD_PARTY_NOTICES.md`.
