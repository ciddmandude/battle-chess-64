# Battle Chess (Godot 4.8)

Open `project.godot` in Godot, press F5 to play. The finished program is `../build/Battle Chess 64.exe`.

- `data/<piece>.json`: animation keys, attack settings. Edit numbers here to retime a move.
- `scripts/moves.gd`: extra attacks, defeats and victory poses. `Game.deal` takes turns through these and the originals in random order.
- The move tester is `demo.tscn` (F6 in Godot), built with `--export-release "Move tester"`. After changing an attack, run `moves_test` with `-- ranges` to measure again how far apart the two stand, then without it to check.
- `scripts/loops.gd`: idle and walking. `scripts/battle.gd`: fight scenes and cameras.
- `pieces/*.tscn`: the models. `scripts/rules.gd`: chess rules. `scripts/title.gd`: the title screen and joining. `scripts/game.gd`: the game, menus and controls. `scripts/ui.gd`: how menus look.
- `scripts/brain.gd`: the computer player. `LEVELS` at the top sets how far each level looks ahead, its time limit in ms, and how much Easy misjudges (`noise`).
- Network games: `scripts/net.gd` is the connection and finding games at home; `scripts/router.gd` opens the router; `scripts/online.gd` has the menus and keeps the two boards equal. The host's list of moves is the true one. Raise `Net.VERSION` when the messages change. Hosting uses the UDP port the host entered (24640 at first), and 24639 to be found at home.
- `net_test` plays two copies in one program, `pair_test` in two. They stay on 127.0.0.1 and use a pretend router, so they never open the real one.
- Rebuild the program: `godot --headless --path . --export-release "Windows Desktop" "E:/Battle Chess/build/Battle Chess 64.exe"`. If it says it can't open the `.tmp` file, run it again, or export to another folder and move the file over.
- Tests are in `tests/`; the first line of each says how to run it. `pose_test` and `fight_test` compare against the originally approved motion, so they are meant to fail if you retime a move on purpose.
- The font is Press Start 2P (`assets/fonts/`), free to ship under the SIL Open Font License. The licence must travel with the game: copy `assets/fonts/OFL.txt` to `../build/Press Start 2P license.txt` and hand out both files together.
- The Picture setting covers everything on screen. `Game.fit` sizes `screen`, a picture of 240 or 480 lines (or as many as the window has), which `shaders/screen.gdshader` enlarges to the window. Menus are always laid out for 240 lines and at least 320 across, with letters 8 or 16 lines tall.
- `scripts/tv.gd` and the same shader make the CRT filter. The curve is worked out in both, once for the picture and once for the mouse, so change them together; `tv_test` checks that they agree in every aspect ratio. New players start with 4:3 and the full filter (`load_options`).
- After changing any text, run `text_test` in a few window shapes: it compares every letter on every screen with the font at 240 lines and checks that nothing runs off the edge.
