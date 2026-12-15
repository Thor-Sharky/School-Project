# Dungeonbound

A small top-down dark-fantasy action dungeon crawler made with **Godot 4.5.1**
(GDScript). Fight slimes and skeletons with your sword, find keys, open
chests and locked doors, and climb out of the dungeon before dawn.

All art, the font, the sound effects and the music are original and are
generated from source by the scripts in `tools/`. No plugins or downloaded
assets are used.

| | |
|---|---|
| ![Main menu](docs/screenshots/main_menu.png) | ![The Forgotten Cells](docs/screenshots/cells.png) |
| ![Flooded Cistern](docs/screenshots/cistern.png) | ![Hall of Bones](docs/screenshots/hall.png) |
| ![Combat in the Hall of Bones](docs/screenshots/combat.png) | ![Treasure vault](docs/screenshots/vault.png) |
| ![Gate of Dawn](docs/screenshots/gate.png) | ![Pause menu](docs/screenshots/pause.png) |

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

The sword swings in the direction you are facing (or moving). You have five
hearts and a short moment of invulnerability after each hit. Walk into a
locked door while carrying the matching key to open it.

## The dungeon

The dungeon is one connected building: an old sun temple that became a
fortress and then a prison. You start in its newest, lowest level and climb
through older and older halls to the temple's original entrance. The five
rooms are parts of a single map, so walls and corridors continue from one
room into the next. `docs/WORLD.md` describes the layout, the story and the
design rules, with a picture of the whole map.

1. **The Forgotten Cells**: the prison where you wake. A row of cells, a guard
   room with a training dummy, and signs that explain the controls.
2. **Flooded Cistern**: the temple's waterworks, with brick piers, a channel
   crossed by bridges and a storeroom. Defeat every slime and an **Iron Key**
   appears. It opens the iron door.
3. **Hall of Bones**: a pillared nave that became an ossuary, with skull
   niches, an altar apse and a collapsed east end. The gate to the vault only
   rises once every skeleton is defeated.
4. **Treasure Vault**: an octagonal reliquary around a raised dais. Open the
   chests. The ornate one holds the **Gold Key**.
5. **Gate of Dawn**: unlock the gold door in the Hall of Bones, then climb the
   grand staircase into daylight to win.

Enemies sometimes drop coins and hearts, and urns can be smashed for loot.
At the end you see your coins, the monsters you slew and your time.

## Project structure

```
Main.tscn                 gameplay root (dungeon, player, camera, HUD, pause menu)
project.godot             settings, input map, autoloads, collision layer names
Assets/
  Sprites/{Player,Enemies,Environment,Items,Effects,UI}   PNG sprite sheets (generated)
  Audio/{SFX,Music}       WAV sound effects and looping music (generated)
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
docs/                     world design, style guide, palette, asset + audio lists, checklist, known bugs
tests/                    headless test suites and screenshot helpers
tools/                    asset, level, theme and audio generators
```

### Autoloads

| Name | Purpose |
|---|---|
| `GameState` | coins, keys, run statistics, victory flag |
| `Events` | signal bus for on-screen notices and sign dialogue |
| `Settings` | music / sound volume and fullscreen, saved to `user://settings.cfg` |
| `AudioManager` | pooled sound effects and cross-fading music |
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
| 9 | interactable | chest prompts, door bump areas, exit stairs |

## Asset pipelines

Every generated file can be rebuilt from source:

| What | Command | Output |
|---|---|---|
| Sprites, tiles, UI art, font | `python3 tools/art/build_all.py` | `Assets/Sprites`, `Assets/Fonts`, `Resources/SpriteFrames`, `docs/ASSETS.md` |
| Prop scenes (columns, altar, bars...) | `python3 tools/make_prop_scenes.py` | `Scenes/Environment` |
| Dungeon map | `python3 tools/rooms/make_layouts.py` | `tools/rooms/layouts.json`, `tools/rooms/preview.txt` |
| TileSet, room scenes, dungeon | `godot --headless --path . -s res://tools/build_dungeon.gd` | `Resources/Tilesets`, `Scenes/Rooms` (5 rooms + `Dungeon.tscn`) |
| Picture of the whole map | `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/render_map.gd -- out=map.png` | a PNG of the whole fortress |
| UI theme | `godot --headless --path . -s res://tools/build_theme.gd` | `Resources/Themes/dungeonbound_theme.tres` |
| Sound effects and music | `python3 tools/audio/make_audio.py` | `Assets/Audio`, `docs/AUDIO.md` |

The Python tools need Python 3 with Pillow and NumPy. The art follows one
shared palette and style guide (`docs/PALETTE.md`, `docs/ART_STYLE.md`).
`docs/ASSETS.md` lists every sprite sheet with its frame size, frame count
and animation speed.

## Tests

```bash
tools/run_tests.sh                 # all suites (headless, about 10 s)
tools/run_tests.sh test_ui         # a single suite
```

| Suite | Covers |
|---|---|
| `test_assets` | every sheet, SpriteFrames, font and UI asset loads with the expected sizes and frame counts |
| `test_player_movement` | 8-way movement, normalised diagonals, wall collision, animations, camera |
| `test_sword_combat` | swing timing, hitbox windows, damage, knockback, i-frames, death |
| `test_enemies` | slime and skeleton AI, contact damage, pathing, loot drops |
| `test_dungeon` | rooms, transitions, active-room enemies, wall/water/platform collision, pathfinding, map connectivity (every room and object reachable), seamless walls between rooms, reload stability |
| `test_progression` | coins, hearts, keys, chests, doors, gate, the full route to victory, game over |
| `test_ui` | audio, music loops and cross-fades, volume settings, HUD, sign dialogue, pause menu, main menu, end screens, scene flow |

The runner exits with code 0 only when every check passes. Screenshots of any
scene can be taken on a virtual display with `tools/screenshot.sh` (see the
setups in `tests/shots/`).

Progress and known issues are tracked in `docs/CHECKLIST.md` and
`docs/KNOWN_BUGS.md`.
