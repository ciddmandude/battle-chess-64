# Battle Chess 64

Chess where the pieces walk across the board and fight for their squares, in the style of an N64 game. Made in Godot.

**[Download for Windows](https://github.com/ciddmandude/battle-chess-64/releases/latest)**: get the zip, unzip it and open `Battle Chess 64.exe`. Nothing needs installing. Windows may show a warning the first time, because the program is not signed.

![Title screen](docs/title.jpg)

| | |
|---|---|
| ![The queen faces a knight](docs/queen.jpg) | ![A knight strikes a pawn](docs/knight.jpg) |
| ![Choosing a move on the board](docs/board.jpg) | ![The knight after winning](docs/victory.jpg) |

## What's in it

- An animated fight for every capture, with three different attacks for each piece, and an ending for checkmate
- Two players on one PC, or one against the computer on easy, medium or hard
- Network games, at home or over the internet
- Mouse and keyboard, or Xbox controllers
- All the rules, including castling, en passant and promotion
- Eight save slots, and moves can be taken back
- 240-line picture, 4:3 screen and a CRT filter, all of which can be changed in Settings

## How to play

Choose New game, then join as Player 1 (blue, moves first) or Player 2 (red). If only one player joins, the computer plays the other side.

| | Mouse and keyboard | Xbox controller |
|---|---|---|
| Join | Click a box | Left or right, then A |
| Choose a piece, then a square | Click, or arrow keys and Enter | Left stick or D-pad, then A |
| Put a piece back | Click an empty square | B |
| Look around | Drag, and the wheel to zoom | Right stick, and triggers to zoom |
| Menu | Esc, or click the bar at the top | Start |
| Say something (network games) | T | Y |
| Full screen | F11 | In Settings |

Squares you can move to are marked green, and captures red. To castle, pick up the king and choose a blue mark.

## Playing over a network

Both players need the same version of the game. There is no server: the two PCs connect directly.

1. The host chooses Network game, then Host a game, enters a port (or keeps 24640) and opens the game. The game shows the host's IP address and port.
2. The other player chooses Network game, Join a game, Enter an IP address, and types that address and port.

- **At home:** games on the same network also show up in a list, under a made-up name such as Brave Bishop, so nothing needs typing.
- **Over the internet:** the host sets "Who can join" to internet. The game then asks the router (UPnP) to open the port, shows the address your friend needs, and closes the port afterwards. If the router doesn't do that, forward the UDP port to the host's PC in the router's settings. Some internet providers share one address between customers, and then nobody can connect from outside; let the other player host instead.
- The first time you host, Windows asks whether the game may use the network. Choose Allow.
- Anyone who has your address and port can join while you are waiting, so give them only to people you trust.

If the connection breaks, the game waits and picks up where it was. Taking back a move and a rematch need the other player's OK.

## Working on the game

Open `godot/project.godot` in [Godot 4.8](https://godotengine.org/) and press F5. [godot/README.md](godot/README.md) explains where things are, how to build the .exe and how to run the tests.

The files outside `godot/` are an earlier browser version that the animations came from.

## Credits

The font is [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) by CodeMan38, under the [SIL Open Font License](godot/assets/fonts/OFL.txt).

This is a fan-made game. It is not connected to the makers of the original Battle Chess, or to Nintendo.
