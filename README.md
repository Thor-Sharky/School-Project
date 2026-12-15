# Dungeonbound

A small top-down dark-fantasy action dungeon crawler made with **Godot 4.5.1**
(GDScript). Fight your way up through a ruined sun temple with sword and dodge
roll: read each enemy's tell, find keys, pray at shrines to save, open the
shortcut, uncover a secret and defeat the Bone Warden at the gate of dawn.

**Version 2.0.0** is a complete rework of the original game, guided by the
*2D Pixel Art, Animation and Top-Down Game Design Handbook*. The original game
is kept as **version 1.0.0**: see [Versions](#versions).

All art, the font, the sound effects and the music are original and are
generated from source by the scripts in `tools/`. No plugins or downloaded
assets are used.

| | |
|---|---|
| ![Main menu](docs/screenshots/main_menu.png) | ![The Forgotten Cells](docs/screenshots/cells.png) |
| ![Flooded Cistern](docs/screenshots/cistern.png) | ![Hall of Bones](docs/screenshots/hall.png) |
| ![Combat in the Hall of Bones](docs/screenshots/combat.png) | ![Treasure vault](docs/screenshots/vault.png) |
| ![Gate of Dawn](docs/screenshots/gate.png) | ![The Bone Warden](docs/screenshots/boss.png) |
| ![Map and objective](docs/screenshots/map_screen.png) | ![Controls remapping](docs/screenshots/controls.png) |

## Running the game

1. Install **Godot 4.5.1** (standard build, not .NET).
2. Open Godot, choose **Import**, and select this folder's `project.godot`.
3. Press **F5** (Run Project). The game starts on the main menu.

From a terminal: `godot --path .`

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move (8 directions) | WASD or arrow keys | Left stick or d-pad |
| Sword attack (press twice for a combo) | J, Space or left mouse button | X / Square |
| Dodge roll | Shift, K or right mouse button | B / Circle |
| Interact (open, pull, pray, read, light) | E | Y / Triangle |
| Map and objective | M or Tab | Back / Select |
| Pause | Esc or P | Start |
| Fullscreen | F11 | |
| Debug view (collision, AI states, paths) | F3 | |
| Menus | Arrow keys + Enter, or the mouse | D-pad + A |

Every action except Esc, F3 and F11 can be rebound in **Controls** (keyboard
and gamepad). **Options** also has screen shake (Full / Low / Off) and
reduced flashing.

The sword swings in the direction you are facing (or moving); press attack
again during the first swing for a back-slash. The dodge roll passes through
attacks and enemies, but not through walls. You have five hearts and a short
moment of invulnerability after each hit. Walk into a locked door while
carrying the matching key to open it. Pray at a sun shrine (E) to heal and
save; if you fall, you rise at the last shrine.

## The dungeon

The dungeon is one connected building: an old sun temple that became a
fortress and then a prison. You start in its newest, lowest level and climb
through older and older halls to the temple's original entrance. The five
rooms are parts of a single map, so walls and corridors continue from one
room into the next. `docs/WORLD.md` describes the layout, the story and the
design rules, with a picture of the whole map.

1. **The Forgotten Cells**: the prison where you wake. A row of cells, a guard
   room with a training dummy, placards that teach the controls, and the
   first shrine.
2. **Flooded Cistern**: the temple's waterworks, with brick piers and a channel
   crossed by bridges. Slimes, crimson slimes that leave acid and bats that
   swoop over the water. Defeat the slimes and an **Iron Key** appears; it
   opens the iron door. In the storeroom, light three sun braziers so they
   burn together for an extra heart.
3. **Hall of Bones**: a pillared nave that became an ossuary. Skeletons, and
   archers that you fight from behind the columns. The gate to the vault rises
   once the skeletons are defeated. A lever opens a shortcut back to the
   cells, and a cracked wall hides an alcove.
4. **Treasure Vault**: a safe reliquary around a raised dais with the second
   shrine. The gold-banded chest holds the **Gold Key**.
5. **Gate of Dawn**: unlock the gold door in the Hall of Bones, pray at the
   last shrine, then face the **Bone Warden** at the top of the grand stair.
   The exit stays sealed until it falls.

Every enemy has one role and one readable tell (pose, glint and sound): see
`docs/DESIGN.md`. Enemies sometimes drop coins and hearts, and urns can be
smashed for loot. At the end you see your coins, the monsters you slew and
your time.

## Project structure

```
Main.tscn                 gameplay root (dungeon, player, camera, HUD, pause menu)
project.godot             settings, input map, autoloads, collision layer names
Assets/
  Sprites/{Player,Enemies,Environment,Items,Effects,UI}   PNG sprite sheets (generated)
  Audio/{SFX,Music,Ambience}  WAV sound effects, music and room ambience (generated)
  Fonts/                  pixel font (BMFont .fnt + .png, generated)
Scenes/
  MainMenu/  Player/  Enemies/  Rooms/  Items/  Environment/  Effects/  UI/
Scripts/
  Player/  Enemies/  Items/  Environment/  Systems/  UI/
Resources/
  SpriteFrames/           animations for every sprite sheet (generated)
  Tilesets/               dungeon TileSet (generated)
  Themes/                 project-wide UI theme (generated)
  default_bus_layout.tres Master / Music / SFX buses
docs/                     design brief, world, style guide, value audit, rubric, palette, asset + audio lists, checklist, known bugs
releases/                 archived source builds of every version (v1.0.0, v2.0.0)
tests/                    headless test suites and screenshot helpers
tools/                    asset, level, theme and audio generators
```

### Autoloads

| Name | Purpose |
|---|---|
| `GameState` | hearts, coins, keys, run statistics, world memory (opened, killed, taken, visited) |
| `Events` | signal bus for notices, dialogue, boss and save events |
| `Settings` | volumes, fullscreen, screen shake, reduced flashing and key bindings, saved to `user://settings.cfg` |
| `AudioManager` | pooled sound effects, cross-fading music and room ambience |
| `SaveGame` | the save file (`user://savegame.json`): versioned, written atomically |
| `SceneFader` | fade-to-black scene changes |

### Collision layers

| Layer | Name | Used by |
|---|---|---|
| 1 | world | walls, props, doors, chests |
| 2 | player | player body |
| 3 | enemy | enemy bodies |
| 4 | player_attack | sword hitbox |
| 5 | enemy_hurtbox | enemy hurtboxes |
| 6 | player_hurtbox | player hurtbox |
| 7 | enemy_attack | contact damage and skeleton strikes |
| 8 | pickup | coins, hearts, keys |
| 9 | interactable | interaction areas, door bump areas, exit stairs |
| 10 | low_obstacles | dais risers and balustrades: stop walkers, not arrows or bats |

## Asset pipelines

Every generated file can be rebuilt from source:

| What | Command | Output |
|---|---|---|
| Sprites, tiles, UI art, font | `python3 tools/art/build_all.py` | `Assets/Sprites`, `Assets/Fonts`, `Resources/SpriteFrames`, `docs/ASSETS.md` |
| Prop scenes (columns, altar, bars...) | `python3 tools/make_prop_scenes.py` | `Scenes/Environment` |
| Dungeon map | `python3 tools/rooms/make_layouts.py` | `tools/rooms/layouts.json`, `tools/rooms/preview.txt` |
| TileSet, room scenes, dungeon | `godot --headless --path . -s res://tools/build_dungeon.gd` | `Resources/Tilesets`, `Scenes/Rooms` (5 rooms + `Dungeon.tscn`) |
| Picture of the whole map | `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/render_map.gd -- out=tests/output/map.png` | a PNG of the whole fortress (`out` is relative to the project) |
| Value (grayscale) audit | `tests/shots/value_audit.gd` + `python3 tools/value_audit.py` | the measurements in `docs/VALUE_AUDIT.md` |
| UI theme | `godot --headless --path . -s res://tools/build_theme.gd` | `Resources/Themes/dungeonbound_theme.tres` |
| Sound effects and music | `python3 tools/audio/make_audio.py` | `Assets/Audio`, `docs/AUDIO.md` |

The Python tools need Python 3 with Pillow and NumPy. The art follows one
shared palette and style guide (`docs/PALETTE.md`, `docs/ART_STYLE.md`); the
tests reject any sprite pixel outside the palette.
`docs/ASSETS.md` lists every sprite sheet with its frame size, frame count
and animation speed.

## Tests

```bash
tools/run_tests.sh                 # all suites (headless, about 15 s)
tools/run_tests.sh test_ui         # a single suite
```

| Suite | Covers |
|---|---|
| `test_assets` | every sheet, SpriteFrames, font and UI asset loads with the expected sizes and frame counts; every sprite pixel is a palette colour |
| `test_player_movement` | 8-way movement, normalised diagonals, wall collision, footsteps, dodge roll, camera |
| `test_sword_combat` | frame data, hitbox windows, combo, dodge cancel, input buffer, damage, knockback, i-frames, death |
| `test_enemies` | slime and skeleton basics, contact damage, pathing, loot drops |
| `test_enemies_v2` | wake-up grace, separation, every enemy's tell and timing, crimson acid, archers and arrows, bats, the Bone Warden |
| `test_dungeon` | rooms, transitions, active-room enemies, wall/water/platform collision, pathfinding, map connectivity (every room and object reachable), seamless walls between rooms, reload stability |
| `test_progression` | coins, hearts, keys, chests, doors, gate, the full route to victory, game over |
| `test_world_v2` | save file, state round trip, interaction, shrines, shortcut, brazier puzzle, cracked wall, boss arena, restore after death, Continue |
| `test_ui` | audio, music loops and cross-fades, volume settings, HUD, sign dialogue, pause menu, main menu, end screens, scene flow |
| `test_ui_v2` | screen shake and flashing options, key remapping, damage marker, objectives, map screen, debug view, occlusion fading, ambience, boss bar |

The runner exits with code 0 only when every check passes. Screenshots of any
scene can be taken on a virtual display with `tools/screenshot.sh` (see the
setups in `tests/shots/`).

Progress and known issues are tracked in `docs/CHECKLIST.md` and
`docs/KNOWN_BUGS.md`. How v2 was checked against the handbook is in
`docs/VALUE_AUDIT.md` and `docs/RUBRIC.md`.

## Versions

| Version | What it is | Where |
|---|---|---|
| **2.0.0** | The handbook rework (this branch): new combat, enemy roles and boss, shrines and saving, map, objectives, remapping, comfort options, ambience | `releases/v2.0.0/` |
| **1.0.0** | The original game | `releases/v1.0.0/` (built from commit `07a0812`) |

Each release folder holds a source zip that opens directly in Godot 4.5.1 and
its release notes. `CHANGELOG.md` lists every change.
