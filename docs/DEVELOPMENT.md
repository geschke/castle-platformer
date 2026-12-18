# Development

Everything you need to build, change and extend the game. How to *play* is in the [README](../README.md);
how to *test* is in [TESTING.md](TESTING.md).

## Requirements

- **Godot 4.8** (tested with 4.8), the standard version, **not** the .NET build. The project uses the GL Compatibility renderer.
- Windows is the main target (exports, save folder). The game itself is plain GDScript and runs wherever Godot does.
- Optional, only for the art scripts in `tools/art/`: Python 3 with Pillow, NumPy, OpenCV (see the script headers).
- Optional, only for the export: PowerShell and the Godot export templates of the matching version.

## Run it

1. Start Godot, choose *Import*, select `project.godot`.
2. Press **F5**. The editor build is a *debug build*: it also offers the test building (*New Game → Test Rooms*) and
   shows the debug overlay all the time (see [TESTING.md](TESTING.md)).

On the command line: `godot --path .`

## Project layout

```
project.godot            autoloads, window, input are set up in code (scripts/autoload/input_setup.gd)
scenes/
  main.tscn              main scene: current room, player, HUD, menu, map
  player.tscn, door.tscn, stairs.tscn, ... one scene per game object
  rooms/<room_id>.tscn   one file per room (generated from sketches, then edited in the editor)
scripts/
  *.gd                   one script per scene (player.gd, door.gd, room.gd, seesaw.gd, ...)
  autoload/              GameState (all game data and rules as data), SaveManager, PlayerProfiles,
                         Settings, InputSetup, AudioManager
assets/                  graphics, sounds, music, fonts (each file listed in assets/LICENSE-ASSETS.md)
tools/
  build_rooms.gd         room sketches -> room scenes
  build_tiles.gd         wall texture sources -> tile atlas
  export.ps1             portable Windows ZIP
  rooms/<building>/      room sketches (text)
  art/                   scripts that draw the graphics
tests/smoke_test.gd      automated test
translations/            castle.pot, de.po
docs/                    these documents
CLAUDE.md                working notes of the author's AI assistant (German), not needed for building
```

Constants live at the top of the script that uses them (`player.gd` holds every tuning value of the walk, jump and
climb). The rules that several scripts share (buildings, game modes, key colours, items) live in
`scripts/autoload/game_state.gd` and nowhere else.

## Buildings and rooms

A **building** is a set of rooms with one treasure. Every building is its own game: its own save games, its own
map, no paths between buildings. Buildings are listed in `GameState.BUILDINGS`:

```gdscript
"ruin": {"title": "Castle Ruin", "start_room": "ruin_breach", "start_spawn": "start"},
```

`"dev_only": true` hides a building in release builds (the test building uses it).

A **room** is a scene `scenes/rooms/<room_id>.tscn` with a script `room.gd` on the root (`room_id`, `title`, `building`,
`map_cell`, `theme`, `look`, `tone`, ...). Rooms are not drawn by hand: write a text sketch, let the tool build the scene, then polish it
in the Godot editor.

1. Write `tools/rooms/<building>/<room_id>.txt` (a character grid plus object lines, see
   [tools/rooms/README.md](../tools/rooms/README.md)). The folder is the building, the file name is the room id.
2. Build it:
   ```
   godot --headless --path . -s tools/build_rooms.gd
   ```
   The tool only builds rooms that do not exist yet and never overwrites a scene. To rebuild one room from its
   sketch, use `-- --replace <room_id>` (this loses edits made in the editor).
3. From then on the `.tscn` is the source of truth. Edit it in the editor.
4. Give the room a `map_cell` (column, row on the building's map; row −1 is one floor up). Interior rooms get their
   wall tone from the row (above ground light, ground floor medium, cellars dark); outdoor rooms use `tone: outdoor`.
   A building that does not look like a castle sets `theme:` and `look:` in every sketch (see "Room themes" below).
5. Connect rooms with doors, stairs or ladders: `target=<room_id>/<spawn_name>`. The spawn is a node under `Spawns` in the
   target room. The spawn to a door stands on the same tile as the door back.
6. Run the smoke test. It checks that every door, stairs and ladder leads to an existing room and spawn, that every
   spawn stands on solid ground, and that the treasure of each building can be reached with the keys, levers and items
   found on the way.

### A new building

1. Sketches in `tools/rooms/<building_id>/`, room ids like `<abbr>_<name>`, one `treasure` object as the goal (optionally with its own `picture`, e.g. the school bell).
2. An entry in `GameState.BUILDINGS`. While the building is unfinished, mark it `"dev_only": true`.
3. English title, German title in `translations/de.po`.
4. Mention it in the README.

### Game rules in one place

| What | Where |
|---|---|
| Game modes (lives, enemies per room and slot tier, whether enemies hurt) | `GameState.MODES` (slot tiers: `ENEMY_TIERS`, export `tier` on each enemy) |
| Key colours | `GameState.KEY_COLORS` (a new colour is one line) |
| Items (title, text, kind: tool, curiosity, food, ...) | `GameState.ITEMS`, sprite `assets/items/<id>_64.png` and `_32.png` |
| Walk, jump, climb values | constants at the top of `scripts/player.gd` |
| Enemy slots | each room has fixed slots; the number of occupied slots comes from the mode, the dice are rolled once per room and saved |
| Curiosity raffle | see below |

### Curiosity raffle

Required items (kind `tool`, `part`, `food`, `heal`) always lie where the room puts them. Curiosities are raffled once per
**new game**: of the N curiosities of a building that may be left out, between `N * CURIOSITY_MIN_FACTOR` and
`N * CURIOSITY_MAX_FACTOR` (constants in `game_state.gd`, 0.5 and 1.0) lie in this game, at least one. A curiosity with
`"always": true` in `ITEMS` is never left out (the posthorn, the hint note in the ruin archive). The test rooms
(`NO_RAFFLE_BUILDINGS`) keep everything.

- `Main.new_game()` calls `GameState.draw_curiosities(map.curiosity_pool(building))`; loading or restarting after a lost
  life never draws again.
- The result is `GameState.active_curiosities` (pickup ids `<room_id>/<node name>`) and is saved as `active_curiosities`.
  A save without the key (older saves) has every curiosity.
- `item_pickup.gd` removes itself when `GameState.curiosity_active()` is false. Rooms and sketches stay unchanged.
- `map_view.curiosity_candidates()` counts all curiosities of a building, `curiosity_total()` only those of the current
  game (inventory and end view "Curiosities x/y").
- Tests seed `GameState.curiosity_rng`.

## Text and translations

Every visible text is an English sentence in the code, wrapped in `tr("...")`. The English sentence is the translation
key. Add each new sentence to **both** `translations/castle.pot` and `translations/de.po`. The files are maintained by hand;
do not let Godot regenerate them. Texts in `GameState.BUILDINGS`, `MODES` and `ITEMS` stay English and are translated at the
place where they are shown. The language is chosen in the options menu (`scripts/autoload/settings.gd`); the names of
the languages are never translated.

Two texts are plain files instead, never translated through gettext: the credits on the title screen
(`assets/ui/credits.txt`, English only) and the about page of the main menu (`assets/ui/about_en.txt`, `about_de.txt`:
paragraphs separated by an empty line; the page reads the file of the current language and falls back to English). Edit
them without touching any code. The export filter `*.txt` takes them along.

## Graphics

- **Wall tiles:** room scenes use a TileMap (32 px grid). An edge atlas (`assets/tiles/atlas_<edges>.png`) holds only the
  shape of each tile; the surface comes from large seamless images in `assets/tiles/src/`, laid over the tiles by
  `assets/tiles/tile_fill.gdshader`. After changing a source or `themes.json`, run
  `godot --headless --path . -s tools/build_tiles.gd`, then `--import`, then `build_tiles.gd -- --tileset`.
- **Room themes:** `assets/tiles/themes.json` (read by `scripts/themes.gd`) lists every theme (`castle`, `school`), its
  edge style (`rough`, `straight`) and its looks; a look names the texture of each layer per tone (`stone` = solid tiles,
  `floor` = optional surface for walking areas, `%` in a sketch, `wood` = platforms, `background`). A room has `theme`,
  `look` and `tone`; together they pick `assets/tiles/tilesets/<theme>_<look>_<tone>.tres`. The castle has one look,
  `default`; the school has `new`, `old`, `shell`, `cellar`, `sanitary`, `gym` (indoor tones) and `outside`, `yard`,
  `site` (tone `outdoor`). Doors and stairs with `style = auto` pick only looks of the room's theme: a look belongs to a
  theme when its id starts with `<theme>_` (`school_glass`), ids without such a prefix belong to the castle. A new theme
  (say `factory`) needs an entry in `themes.json`, its textures and `factory_*` door pictures, but no code. All rooms of
  a building share one theme (smoke test). Test room: `test_school` (#100, door "School" in `test_seesaw`).
- **Everything else** (doors, items, enemies, props, stairs, spouts, the seesaw) is drawn by scripts in `tools/art/`
  or generated and then cut out; see [tools/art/README.md](../tools/art/README.md). Sprites come as `<name>.png` and
  `<name>_2x.png` (the 2x file is drawn at half size, so it stays sharp).
- **Licence bookkeeping:** every graphic, sound and font gets a row in [assets/LICENSE-ASSETS.md](../assets/LICENSE-ASSETS.md)
  the moment it enters the project (what it is, where it comes from, licence).
- Rules for sprites: no text or letters in the picture (the game draws text), no brand look, nothing traced from a real
  protected work.

## Audio

`AudioManager` (autoload) plays sound effects by id (`AudioManager.play_sfx("lever_pull")`) and the music
groups. Files live in `assets/audio/sfx/` and `assets/audio/music/`; the list of effects is in
[assets/audio/SOUNDS.md](../assets/audio/SOUNDS.md). A missing sound is silent and logs one line. Placeholder
sounds are generated by `godot --headless --path . -s tools/make_placeholder_sounds.gd`.

## Save games

Location: `user://` which is `%APPDATA%\CastlesAndThings` on Windows (the folder name is fixed by
`config/custom_user_dir_name` in `project.godot`; it stays the same if the game is renamed). From the editor:
*Project → Open User Data Folder*.

```
players.cfg                      only remembers the last active player
players/<id>/settings.cfg        language, volumes, mute, autosave
players/<id>/progress.json       buildings cleared by this player
players/<id>/<building>_manual.json            manual save
players/<id>/<building>_autosave_0..2.json     three rotating autosaves (the oldest is overwritten)
```

Saves are JSON. They are written to a `.tmp` file first and renamed, so a crash cannot destroy a save. What gets stored
is the *last safe position* (standing on solid ground), not the current one, so loading never drops you into a pit.

## Export (Windows beta)

```
./tools/export.ps1             # Godot from -Godot <path>, $env:GODOT, or godot on the PATH
```

The script builds a single `.exe` (the PCK is embedded) with the preset "Windows Desktop" into
`build/CastlesAndThings-<version>/`, adds `LICENSE`, `LICENSE-ASSETS.md`, `THIRD-PARTY.txt` (the Godot licences, read from
the engine by `tools/export_licenses.gd`) and `README-PLAYER.txt` (template `tools/export/README-PLAYER.txt`), zips
everything to `build/CastlesAndThings-<version>-windows-x64.zip` and writes a `.sha256` file.

- The version comes from `config/version` in `project.godot` (it is also shown bottom right in the main menu).
  `file_version` and `product_version` in the export preset must match it (`0.1.0-beta3` → `0.1.0.3`); the script checks.
- The export templates of the exact Godot version must be installed (*Editor → Manage Export Templates*).
- The exe is not signed, so Windows warns once on the first start.
- Nothing is uploaded anywhere; the script only writes into `build/`.

## Conventions

- GDScript with tabs, typed variables and parameters where it is cheap.
- Pure logic goes into small `static func`s (for example `Seesaw.plank_angle`) so the smoke test can check them without a scene.
- Commit messages in English, one topic per commit.
- Run the [smoke test](TESTING.md) before every commit; it must stay green.
- Keep these documents current: if a control, a folder, a command or a rule changes, change the matching text in the same commit.
