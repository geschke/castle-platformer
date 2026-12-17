# Room sketches

Text sketches from which `tools/build_rooms.gd` builds the room scenes:

```
godot --headless --path . -s tools/build_rooms.gd                     # builds all missing rooms
godot --headless --path . -s tools/build_rooms.gd -- --replace room_02 # rebuilds exactly this one room
```

**The tool never overwrites an existing `.tscn`**, except the one room behind `--replace`.
After building, the `.tscn` is the source of truth; edit it in the Godot editor. Anyone who uses
`--replace` afterwards loses the changes made in the editor.

Location: `tools/rooms/<building>/<room_id>.txt`. The file name is the `room_id`, the folder is the building.

**Rule:** Keys, items, armour and treasure must be at least 6 tiles horizontally away from every spawn when they are at
the same height (less than 3 tiles above or below, including on top of a block you jump onto). Coins are exempt. The smoke test checks it.

**Rule:** The spawn for a door or stairs stands on the same tile as the door back (`spawn from_x at=` = `at=` of the door).

## Structure

```
title: Kitchen
building: town_palace
map_cell: -1,0
number: 4
########################################
#......................................#
...                                         (23 lines of 40 characters)
########################################
door   ToHall   at=37,19 target=room_01/from_kitchen label="Entrance Hall"
```

Header lines: `title`, `building`, `map_cell`, `number`, optional `all_enemies: true` (test rooms) and
`dark: true` (dark room, a circle of light around Arnold, larger with the lantern) and `tone: light|mid|dark|outdoor`
(tone of the wall; default `light`: light above ground, medium on the ground floor, dark in cellars; `outdoor` = outdoor room with
rubble stone wall and paving, no background wall) and `backdrop: day` or `backdrop: school` (a picture behind everything for outdoor rooms, `assets/outdoor/backdrop_<id>.png`:
`day` the castle mountain, `school` a cloudy sky over trees, for every outdoor room of the school),
and `theme:` and `look:` (default `castle` and `default`; the school uses `theme: school` with `look: new`, `old`, `shell`,
`cellar`, `sanitary`, `gym` or, with `tone: outdoor`, `outside`, `yard`, `site`, `scaffold` (like `site`, lighter facade); the list is `assets/tiles/themes.json`).
Comment lines start with `//`.

## Grid (one character = one tile, 32 px)

| Character | Meaning |
|---|---|
| `.` | empty |
| `#` | stone (collision) |
| `=` | wooden platform (collision) |
| `H` | ladder: every vertical run becomes one ladder, the top is the ladder head (can be walked on from above). An `H` in a floor row is the shaft |
| `|` | rope. Leave enough below: it can only be grabbed while the feet are above the end of the rope |
| `~` `_` `x` | water, pit, grate (hazards; connected areas become one rectangle, cut off at the bottom edge of the room) |
| `S` | secret wall (looks like stone, you walk through it) |
| `c` | coin |
| `%` | floor surface of the look (collision): paving outdoors in the castle, linoleum, wood, concrete ... in the school; only for looks with a floor (not the castle indoors); joins stone without a visible edge |
| `W` | facade: looks like stone, no collision (Arnold walks in front of it, e.g. a building wall with a door) |
| `/` `\` | ramp (stairs in the room), 45 degrees: a diagonal chain becomes **one** ramp, `/` rises to the right, `\` to the left. The cells below the slope stay `.` |

The top edge of the floor in row 20 is at y = 640. A jump clears a good 3 tiles of height and
about 5 tiles of width; wider gaps are reported by the tool as a hint (not an error).

## Object lines

`type Name key=value ...`, texts with spaces in `"..."`, `\n` = line break.
`at=column,row` is the tile the object stands in (feet at the bottom of the tile,
items in the middle of the tile).

| Type | Parameters |
|---|---|
| `door` | `target=room/spawn`, optional `key=red`, `label="..."`, `dev_only=true`, `inside_only=true` (opens only from the other side, e.g. a main entrance: locked from here until it was opened from inside, then open both ways), `required_item=` (a tool, e.g. `cutter`), `unlocked_style=` (the look once it is open, e.g. `school_osb` for a door with barrier tape `school_osb_taped`; give it on both sides), `style=` (a look from `assets/doors/doors.json`, default `auto` = a stable pick among the looks of the room's theme; both sides of a passage must match) |
| `stairs` | `kind=up`/`down`, otherwise like `door` |
| `key` | `color=red` (colours from `GameState.KEY_COLORS`) |
| `item` | `id=...` (from `GameState.ITEMS`) |
| `armor`, `treasure` | only `at` (armour optionally `hits=5`, the treasure optionally `picture=res://…_2x.png`, the building's own goal picture drawn at half size, and `say="..."`, what Arnold says when he takes it) |
| `coin` | coin like `c` in the grid, for tiles that should keep their facade (`W`) (`c` makes the tile empty) |
| `lever` | optional `one_way=true` |
| `fireplace` | feet = middle of the lower edge of the fireplace (fireplace gag, needs `firewood`, `lighter`, `fuel_can` in other rooms) |
| `squirrel` | feet, in a corner of the room, `facing=-1` looks left (towards the middle of the room), optional `flee_distance`, `flee_run` |
| `cow` | cow gag, feet = middle of the lower edge (about 100 px wide, free on the floor, not against a wall), `facing=-1` mirrored; at most one per building |
| `chair_spot` | place for the folding chair (puzzle), feet = floor, middle of the chair, optional `spot_width=64`; a ledge next to it about 120 to 140 px above the floor (too high without the chair, reachable with it); the chair (`item … id=folding_chair`) lies somewhere else |
| `seesaw` | seesaw for the medicine ball (puzzle): a plank on a barrel, `at` = the tile at whose lower left corner the pivot stands (floor under the barrel), `direction=right` (ledge on the right) or `left`. The plank reaches 3 tiles to each side; the ledge is 4 tiles above the floor and starts exactly 3 tiles beside `at` (with `right` in column `at`+3). The ball (`item … id=medicine_ball`) lies somewhere else |
| `spout` | water spout (decoration, water runs all the time): `at` = tile of the upper left corner of the picture, `kind=beard`/`lion`/`pipe`, `fall=174` (px from the outlet to the floor), optional `flip=true`, optional `setting=auto`/`indoor`/`outdoor` (which remarks Arnold makes; `auto` = outdoor in outdoor rooms). Stands in front of the facade, no collision. Arnold gets wet when he walks under it (tint, drops, a dry remark), the nearest spout trickles |
| `prop` | decoration without effect, feet = middle of the lower edge, `kind=spruce` (kinds in `prop.gd` `KINDS`), optional `width=960` (picture repeated side by side, e.g. `grass_top`, `fence_iron`), `flip=true` |
| `ramp` | flatter stairs: `at` = tile where it starts at the bottom, `steps=4`, `step_width=64` (64 = about 27 degrees), `step_height=32`, `direction=right`/`left` |
| `backwall` | plain wall surface behind a facade, so the sky does not show through its gaps (ladder shafts, deck edges): `at` = upper left tile, `size=38,18` in tiles (must stay inside the room), `texture=school_brick` (a texture in `assets/tiles/src/` without the tone), `tone=light`/`mid`/`dark`, optional `shade=0.9` (brightness factor). Lies right above the background layer, below the facade and the tiles; no collision |
| `gate` | `at` = upper left tile, `size=1,5` in tiles, `lever=Name` or `lever=room/Name` |
| `drawbridge` | drawbridge: `at` = tile in which the hinge stands (hinge = its lower left corner, i.e. the top edge of the floor below), `length=256` (px), `side=right`/`left` (where it reaches when lowered), `lever=Name` or `lever=room/Name`. Raised, it stands vertically at the hinge, without collision. The reachability check assumes that everything on the hinge side (opposite the tip) at the height of the bridge or above can only be reached with the lever; exits on the ground below a raised walkway count as reachable on foot |
| `enemy Name walker` | feet, `direction=-1`, `speed_min`, `speed_max` |
| `enemy Name flyer` | middle of the tile, `travel=8,0` in tiles, `speed`, `wait`, `phase` |
| `enemy Name spider` | anchor point = top edge of the tile, `drop` in px, `wait_top`, `wait_bottom` |
| (all enemies) | optional `tier=beginner`/`advanced`/`expert` (default `beginner`): beginner slots are used in every mode with enemies, advanced slots only in Advanced and Expert, expert slots only in Expert. Every entrance needs at least one beginner slot far enough away |
| `spawn` | feet |
| `ladder`, `rope` | `at` = any tile of the ladder: gives it its name, ladder optionally `up=room/spawn`, `down=room/spawn` |
| `text` | caption, `at` = upper left corner, `text="..."`, optional `size=18` |

Further `key=value` pairs are set as a property of the node (type as in the script).
Errors (unknown character, wrong line length, unknown property ...) name the line.
