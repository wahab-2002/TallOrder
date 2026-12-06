# Tall Order v1.0

A pixel-art platformer by Abdul Wahab Ahmed. Pip changes size to fit different terrain and use different moves.

## Run

Extract the archive for your platform from `export/v1.0/`. Keep the files from each archive together.

| Platform | Archive | Launch |
| --- | --- | --- |
| Windows (x86_64) | `TallOrder-v1.0-windows.zip` | Run `TallOrder.exe`. The build is unsigned. If Windows shows **Windows protected your PC**, click **More info**, then **Run anyway**. |
| macOS | `TallOrder-v1.0-macos.zip` | The app is unsigned. In Finder, right-click **Tall Order.app** and choose **Open**. If macOS still blocks it, try opening it once, then use **System Settings → Privacy & Security → Open Anyway**. [Apple Support](https://support.apple.com/en-us/102445) |
| Linux (x86_64) | `TallOrder-v1.0-linux.zip` | In the extracted folder, run `chmod +x TallOrder.x86_64`, then `./TallOrder.x86_64`. Keep `TallOrder.pck` beside it. |

If a release build won't start on your platform, open `project.godot` in Godot 4.7 and press **F5**. You can also run `godot --path .` from the project root. Exporting from source requires the matching Godot release templates.

The project uses the GL Compatibility renderer. Start at the title, select **Arcade** and a hero, then play Stages 1–4. **Practice** lets you choose a stage without saving a high score. Arcade high scores and settings save to `user://highscores.json` and `user://settings.cfg`.

After 15 seconds of title-screen inactivity, the game shows the high score table. Press any key to return to the title.

Music defaults to three bars and sound effects to eight. Both sliders mute at zero, with steps 1, 3, and 8 set to −30, −14, and −4 dB. Older volume settings reset to these defaults once.

You start with three lives. At Game Over, press Jump within nine seconds to continue with three lives at a cost of up to 5,000 points.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | Left / Right or A / D | D-pad or left stick |
| Jump | Z or Space | A / south face button |
| Grow | X or E | Right bumper |
| Shrink | C or Q | Left bumper |
| Slam while Big and airborne | Down or S | D-pad or left stick down |
| Pause or resume | Enter or Esc | Start |
| Navigate menus | Arrow keys or W / A / S / D | D-pad or left stick |
| Confirm or advance | Z or Space | A / south face button |
| Back in menus | X or Esc | Right bumper or Start |

Small can jump again in midair. Normal can slide against walls and jump away from them. Growing from Normal to Big in midair also starts a slam. Retracted Turtle spikes are safe during the warning flash. Small bounces on a Turtle, and Normal can defeat it from above while its spikes are in.

Debug keys, including the numbered stage shortcuts, are available in the editor and debug exports. Release builds disable them. The regular Practice menu is available in release builds.

| Debug key | Action |
| --- | --- |
| 1–4 | Load Stage 1–4 |
| F1 | Unlock all sizes |
| F2 | Toggle collision outlines |
| F3 | Show size, velocity, and the last jump's height and distance |

Fruit, enemy defeats, boxes, and checkpoints show the points awarded at their location. Enemy popups include the combo multiplier, and awards during MEGA show the doubled value.

## Playtest logs

The playtest logger runs in release builds. Combat, perks, extra lives, life losses, and Game Over are included in the event log. Each attempt writes events to `user://playtest_logs/session_<date_time>.csv`. Clearing the stage adds a matching `_summary.csv` with time, deaths, and hits per beat. The timer excludes pauses and the Melon freeze.

| Platform | Log folder |
| --- | --- |
| macOS | `~/Library/Application Support/Godot/app_userdata/Tall Order/playtest_logs/` |
| Windows | `%APPDATA%\Godot\app_userdata\Tall Order\playtest_logs\` |
| Linux | `~/.local/share/godot/app_userdata/Tall Order/playtest_logs/` or the equivalent under `$XDG_DATA_HOME` |

## Credits

- Game by Abdul Wahab Ahmed.
- Pixel Adventure 1 by Pixel Frog, CC0. [Asset pack](https://pixelfrog-assets.itch.io/pixel-adventure-1)
- Pixel Adventure 2 by Pixel Frog, CC-BY 4.0. [Asset pack](https://opengameart.org/content/pixel-adventure-2) · [License](https://creativecommons.org/licenses/by/4.0/)
- 5 Chiptunes (Action) by Juhani Junkala (SubspaceAudio), CC0. [Music pack](https://opengameart.org/content/5-chiptunes-action)
- 4 Chiptunes (Adventure) by Juhani Junkala (SubspaceAudio), CC0. [Music pack](https://opengameart.org/content/4-chiptunes-adventure)
- 512 Sound Effects (8-bit style) by SubspaceAudio, CC0. [Sound pack](https://opengameart.org/content/512-sound-effects-8-bit-style)
