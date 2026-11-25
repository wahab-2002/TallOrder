# Tall Order

A pixel-art platformer by Abdul Wahab Ahmed. Pip changes size to fit different terrain and use different moves.

## Run

Open `project.godot` in Godot 4.7 and press **F6** with `scenes/game.tscn` open, or press **F5** from any scene. From a terminal at the project root, run `godot --path .`.

The project uses the GL Compatibility renderer. Export presets are included for Windows, macOS, and Linux. Install the matching Godot export templates and create the `export/` directory before exporting.

This build starts in Stage 1. In the editor or a debug export, use **1–4** to load any stage. Fans, arrows, and other placeholder objects are visual only, so routes that depend on them are incomplete.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | Left / Right or A / D | D-pad or left stick |
| Jump | Z or Space | A / south face button |
| Grow | X or E | Right bumper |
| Shrink | C or Q | Left bumper |
| Slam while Big and airborne | Down or S | D-pad or left stick down |
| Pause or resume | Enter or Esc | Start |

Small can jump again in midair. Normal can slide against walls and jump away from them. Growing from Normal to Big in midair also starts a slam.

| Debug key | Action |
| --- | --- |
| 1–4 | Load Stage 1–4 |
| F1 | Unlock all sizes |
| F2 | Toggle collision outlines |
| F3 | Show size, velocity, and the last jump's height and distance |

## Credits

- Game by Abdul Wahab Ahmed.
- Pixel Adventure 1 by Pixel Frog, CC0. [Asset pack](https://pixelfrog-assets.itch.io/pixel-adventure-1)
- Pixel Adventure 2 by Pixel Frog, CC-BY 4.0. [Asset pack](https://opengameart.org/content/pixel-adventure-2) · [License](https://creativecommons.org/licenses/by/4.0/)
- 5 Chiptunes (Action) by Juhani Junkala (SubspaceAudio), CC0. [Music pack](https://opengameart.org/content/5-chiptunes-action)
- 4 Chiptunes (Adventure) by Juhani Junkala (SubspaceAudio), CC0. [Music pack](https://opengameart.org/content/4-chiptunes-adventure)
- 512 Sound Effects (8-bit style) by SubspaceAudio, CC0. [Sound pack](https://opengameart.org/content/512-sound-effects-8-bit-style)
