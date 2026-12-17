# Castles and Things

*Arnold Takes a Walk*

A small 2D platformer for casual players. Arnold, a bearded walker in a yellow rain jacket with a very small daypack, walks through castles:
find keys, open doors, pull levers, discover secret passages, and look for the treasure. Offline, single player, no
story baggage, and a dry sense of humour.

Made with [Godot](https://godotengine.org) 4.8 (GDScript). Code under the MIT licence.

## What is in the game

- **Three buildings, each a game of its own:** the *Town Palace* (13 rooms: cellar to tower, plus a courtyard), the
  *Castle Ruin* (25 rooms: a moat with a drawbridge, a roofless hall, a chapel, a dungeon, a dark cave) and the
  *Old School* (30 rooms, half renovated, half building site: scaffolding, a gym, a boiler room, a bell on the roof).
  Find the treasure to clear a building, then keep exploring if you like.
- Keys in four colours, tool doors, levers and gates, secret walls, a folding chair, a seesaw
  and a medicine ball.
- Four modes: **Relaxed** (infinite lives, friendly enemies: bumping into one only pushes Arnold back, he apologises), **Beginner** (5 lives, a few enemies you can stomp), **Advanced** (3 lives, more enemies) and **Expert** (3 lives, many enemies). In all of them you can stomp walkers and flyers.
- Automatic map, inventory, quick save, three rotating autosaves, several player profiles on one PC.
- English and German, keyboard or controller.
- Nothing is sent anywhere. The game works completely offline.

## Play

**Windows build (beta):** unzip, start `CastlesAndThings.exe`. Nothing gets installed. The exe is not signed, so Windows may
warn you once. The ZIP contains `README-PLAYER.txt` with the details.

**From source:** install the standard (not .NET) version of Godot 4.8, choose *Import*, select `project.godot`, press **F5**.
See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

### Controls

| Action | Keyboard | Controller |
|---|---|---|
| Walk | Arrow keys / A D | Stick / D-pad |
| Jump | Space | A |
| Climb, stairs | Arrow up/down / W S | Stick / D-pad |
| Open door, use things | E / Enter | X |
| Map | Tab | Back |
| Inventory | I | Y |
| Use item | U | B |
| Menu, pause | Esc | Start |
| Quick save / quick load | F5 / F9 | – |
| Sound off/on | M | – |
| Key overview | H | – |

### Save games

The game saves by itself when you change rooms, every 30 seconds and when you quit (three rotating slots per building).
Save games live in `%APPDATA%\CastlePlatformer`, one folder per player profile. Delete the folder to start fresh.

## Documentation

- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): building, project layout, rooms and buildings, translations, assets, export.
- [docs/TESTING.md](docs/TESTING.md): automated tests, test rooms, the debug overlay, how to report a bug.
- [tools/rooms/README.md](tools/rooms/README.md): the text format for room sketches.
- [tools/art/README.md](tools/art/README.md): the scripts that draw the graphics.
- [assets/LICENSE-ASSETS.md](assets/LICENSE-ASSETS.md): origin and licence of every graphic, sound and font.
- `CLAUDE.md` holds the working notes and work orders of the author's AI coding assistant (German). It is not needed to play or to build the game.

## Licence and credits

- Code: MIT, see [LICENSE](LICENSE).
- Graphics, sounds, music and fonts: each file is listed with its origin and licence in
  [assets/LICENSE-ASSETS.md](assets/LICENSE-ASSETS.md).
- Game design and music: Ralf Geschke (music made with Suno AI). Visuals: Gemini and own drawings made with code.
  Code: Claude Code. Engine: Godot (MIT, © Juan Linietsky, Ariel Manzur and contributors).
