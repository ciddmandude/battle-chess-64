# Battle Chess (Godot 4.8)

Open `project.godot` in Godot, press F5 to play. The finished program is `../build/Battle Chess 64.exe`.

- `data/<piece>.json`: animation keys, attack settings. Edit numbers here to retime a move.
- `scripts/loops.gd`: idle and walking. `scripts/battle.gd`: fight scenes and cameras.
- `pieces/*.tscn`: the models. `scripts/rules.gd`: chess rules. `scripts/title.gd`: the title screen and joining. `scripts/game.gd`: the game, menus and controls. `scripts/ui.gd`: how menus look.
- `scripts/brain.gd`: the computer player. `LEVELS` at the top sets how far each level looks ahead, its time limit in ms, and how much Easy misjudges (`noise`).
- Rebuild the program: `godot --headless --path . --export-release "Windows Desktop" "E:/Battle Chess/build/Battle Chess 64.exe"`. If it says it can't open the `.tmp` file, run it again.
- Tests are in `tests/`; the first line of each says how to run it. `pose_test` and `fight_test` compare against the originally approved motion, so they are meant to fail if you retime a move on purpose.
