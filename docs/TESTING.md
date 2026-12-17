# Testing

## Automated test (smoke test)

```
godot --headless --path . -s tests/smoke_test.gd
```

It runs without a window, takes about two minutes, prints one line per check and ends with `ALL TESTS PASSED`
(exit code 0) or lists the failures (exit code 1). It must be green before every commit.

What it covers:

- **Player:** walking, jumping, climbing (ladders, ropes), stairs, ramps, falling damage.
- **Rooms:** every room loads and fits the screen, every door, stairs and ladder leads to an existing room and spawn, spawns stand on solid ground,
  enemy slots keep their distance from the entrance, keys and items keep their distance from spawns,
  a ladder through a floor ends flush with it (otherwise the hole next to its top stays open), no walker starts inside a wall or a ramp, no two pickups lie on the same spot, no tile reaches into a door or stairs.
- **Reachability:** for each building a search over rooms, keys, levers, gates, drawbridges and items proves that the treasure
  can be reached and that no key lies behind its own door.
- **On foot inside a room:** every room becomes a grid of 32-px cells (tiles, ramps, ladders, hazards; bridges down,
  seesaws tipped, chairs unfolded). From every spawn Arnold must reach every other spawn by walking, falling, climbing
  and jumping (3 cells up, 5 across, a little less than the real jump). This finds a block too high to jump between two
  doors, or stairs that can only be climbed from one side (`walk_blocked()` in the smoke test).
- **Puzzles:** levers and drawbridge, secret walls, the folding chair, the seesaw, the fireplace gag, the cow.
- **Game rules:** lives and modes, armour, boost food, items and the inventory, translations (every text has a German entry).
- **Save games:** manual save and load, autosave rotation, the last safe position, broken files, profiles, per-building saves.
- Every script error or `push_error` during the run counts as a failure, even if the checked function carries on.

The test plays as the profiles `__test__` and `__test_b__` and only ever deletes their folders. Real player profiles are
never touched (the test checks this at the end).

## Test rooms

The editor build (a debug build) has an extra building, **Test Rooms**, with greybox rooms for single mechanics: climbing,
hazards, enemies, ramps, a courtyard, the hearth, the seesaw, the school look and more. Choose *New Game → Test Rooms*.
Release builds do not contain it. To see the game as a player sees it, export a build (see [DEVELOPMENT.md](DEVELOPMENT.md)).

## Debug overlay

**Hold F3 for two seconds** to show the overlay in the bottom left corner: room number and id, and a second line with version, position (with tile) and FPS.
Hold F3 again to hide it. In the editor build it is always on. Bug reports should include the room number.

## Playtests

When you test a build, a short note helps a lot:

- the version (bottom right in the main menu),
- what you did and what went wrong (or what felt wrong: too hard, too empty, a jump that is not fair),
- the room number from the debug overlay,
- the save game, if it is about a state you cannot easily reach again (the files are in `%APPDATA%\CastlePlatformer`,
  see [DEVELOPMENT.md](DEVELOPMENT.md)); to start completely fresh, delete that folder.

Things that are deliberately rough at the moment: some sound effects are placeholders (ugly on purpose), and texts
may still change.
