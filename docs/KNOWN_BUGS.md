# Known Bugs & Limitations

Severity: **critical** (blocks play) · **major** · **minor** · **cosmetic**

| # | Severity | Status | Description |
|---|---|---|---|
| 1 | critical | **fixed** (Stage 6) | Engine crash (`Index p_index = 0 is out of bounds`, segfault in node sorting) when Main was loaded again after loot had dropped. **Cause:** `tools/build_dungeon.gd` let Godot auto-name duplicate siblings, so room scenes saved names like `@Node2D@14`. Godot generates the same `@Type@N` names for children added at runtime without a uniqueness check; a dropped coin could take a saved name, drop out of its parent's child map and linger in the process list after the room was freed. **Fix:** the builder now names every entity `<Name>_<x>_<y>` and refuses to save `@` names. Regression tests: `test_dungeon` (scene scan + 3 reload cycles with runtime spawns). |
| 2 | minor | **fixed** (Stage 6) | Loot could come to rest one pixel inside a pillar (landing check used the un-rounded position). Pickups now test the cell of the rounded resting spot and hop to a free cell if needed. |
| 3 | cosmetic | **fixed** (Stage 7) | Door messages and sign bubbles used Godot's default font and were darkened by the dungeon's CanvasModulate. They now go through the `Events` bus to the HUD (a CanvasLayer, unaffected by CanvasModulate) in the pixel font. |
| 4 | minor | **fixed** (Stage 7) | "ObjectDB instances leaked at exit" for sounds still playing when the game quit. `AudioManager.release_all()` stops and drops every stream before quitting (Quit buttons, window close, test runner). |
| 5 | minor (tooling) | **fixed** (Stage 7) | The test runner hung instead of failing when a suite had a parse error. It now reports the suite as a failure and exits with code 1 (verified by a deliberate parse error). |
| 6 | cosmetic | **fixed** (Stage 7) | 9-slice panel centres showed big blocks (a dither pattern stretched by the 9-slice); slider tracks were invisible (zero content height). Panel centre is now flat; slider styles have 3 px content margins. |
| 7 | minor (tooling) | **fixed** (redesign) | `build_dungeon.gd` looked up wall-top atlas cells with `Array.has()` on JSON arrays, which hold floats, so the check could miss. It now keys a dictionary by `Vector2i`. |
| 8 | minor (tests) | **fixed** (redesign) | Two progression tests failed on the new map because the warp points stood next to loot: the coin magnet collected a coin mid-count. The warps now use clear spots: the cistern landing and the vault's north side. |
| 9 | cosmetic | **fixed** (v2.0.0) | The objective panel grew to 664 px and was drawn at the bottom of the screen: a Label with autowrap inside a PanelContainer works out its height from a too-narrow width. The HUD now wraps objective text itself (`HUD.wrap_text`). |
| 10 | minor | **fixed** (v2.0.0) | The map screen showed the secret alcove behind the cracked wall, chest included. Cells behind an unbroken cracked wall now stay hidden until it breaks (`MapScreen.hidden_cells`, tested in `test_ui_v2`). |
| 11 | minor | **fixed** (v2.0.0) | After Interact was rebound, the prompt above objects kept showing the old key until it was shown again. The prompt now redraws on `Settings.bindings_changed`. |
| 12 | minor (tooling) | **fixed** (v2.0.0) | Loading a settings file without an `[input]` section logged engine errors (`ConfigFile.get_value` on a missing key). Keys are now checked with `has_section_key` first. |
| 13 | minor (tests) | **fixed** (v2.0.0) | Test runs wrote to the player's own `user://settings.cfg`. Tests and screenshots now use their own settings files and reset them. |
| 14 | major (readability) | **fixed** (v2.0.0) | Found by the value audit: away from torches the knight had the same value as the floor (19–22 % of pixels separated), and the vault's gold-key chest and the cistern bats disappeared in grayscale. Fixed with the knight's light, the candelabra move, the gold-banded chest and new bat values (`docs/VALUE_AUDIT.md`). |
| 15 | minor (tooling) | **fixed** (v2.0.0) | `tools/screenshot.sh hold=attack` never swung the sword, because attacks are read from input events. `tests/shots/room_view.gd` now has an `ATTACK=<dir>` option that sends a real event. |

## Limitations (not bugs)
- (v1.0.0 only) Walking through a doorway, the knight was mostly hidden under the lintel for about a third of a second. In v2.0.0 lintels and arches fade while an actor is under them.
- Enemies that stand far from any light read weakly in grayscale; skeleton archers are the biggest risk because they shoot from range. Details and the next change to test: `docs/VALUE_AUDIT.md`.
- Floor hearts, the vault's side chests and unlit shrines also read weakly in grayscale (same file).
- The game has not yet been playtested by people who had not seen it; `docs/RUBRIC.md` lists what such a test should look for.
- Audio could not be heard in the build container (no sound device); it was verified numerically and via engine state only.
- Fullscreen and physical gamepads were not tested in this environment.
