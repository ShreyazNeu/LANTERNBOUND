# LANTERNBOUND
### The Last Light Below

![Lanternbound cover](media/cover.png)

A top-down pixel-art action adventure set in a drowned city. Carry a lantern through six sunken districts, restore the light, uncover lost memories and confront the Wardens. Complete the story to unlock three Echo Trials.

## Features

- Six story districts and three postgame challenge arenas
- Lantern combat, dodge, guardians and multi-phase bosses
- Collectible shards, memory journal and district replay
- Local progress, difficulty and accessibility settings
- Original pixel art, sound effects and six looping music tracks

## Play from source

1. Clone or download this repository.
2. Open `project.godot` in Godot 4.8.
3. Allow Godot to import the assets, then press **F5**.

The project uses the GL Compatibility renderer. Export presets for Windows x64, Linux x64 and Web are included; install the matching Godot export templates to build a standalone game.

## Controls

| Action | Keyboard | Controller |
| --- | --- | --- |
| Move | WASD / arrow keys | Left stick / D-pad |
| Lantern pulse | Space / J | X |
| Dodge | Shift / K | B |
| Interact | E / L | A |
| Pause / resume | Esc / P | Start |
| Fullscreen (desktop) | F11 | — |

Mobile Web uses landscape touch controls. Save data is local; choosing Continue after quitting restarts the current district at its entry checkpoint.

## Project structure

- `src/` — gameplay, levels, UI, input, audio and progression
- `assets/` — pixel art, fonts, music and editable asset scripts
- `tools/` — original asset-generation scripts
- `media/` — cover artwork
- `licenses/` and `assets/ui/OFL-*.txt` — third-party notices

## Third-party notices

Built with [Godot Engine](https://godotengine.org/). The Godot notices are in `licenses/`; Barlow Condensed, DM Mono and DM Sans are distributed under the SIL Open Font License, with their notices in `assets/ui/`.
