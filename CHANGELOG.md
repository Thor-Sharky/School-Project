# Changelog

All notable changes to Dungeonbound. Versions follow semantic versioning
(MAJOR.MINOR.PATCH). Archived builds of every release are in `releases/`.

## [2.0.0] — 2026-12-15

A complete rework of the game based on the *2D Pixel Art, Animation and
Top-Down Game Design Handbook*. See `docs/DESIGN.md` for the design brief.

### World, progression and saving
- Three sun shrines (cells, vault, before the boss): Pray to heal and save. After death, *Rise at the Shrine* returns to the last save; the main menu offers *Continue*
- Save file: one versioned JSON file, written atomically, with stable ids for every persistent object; unreadable or newer files are ignored with a notice
- The world remembers: opened chests and doors, killed monsters, taken pickups, broken walls, pulled levers, solved puzzles, the defeated boss
- One interaction key for everything, with a "[E] Open / Pull / Pray / Read / Light" prompt above the one object that will react
- Lever shortcut: a forgotten stair from the Hall of Bones back down to the cells
- Storeroom puzzle: light three sun braziers so they burn together to reveal a heart container (+1 heart)
- A cracked wall in the Hall of Bones hides an alcove (three sword blows)
- Lore tablets tell the temple's story
- Encounters reordered to teach, test, combine and remix; the vault is now a safe reward room
- Boss arena: a ward seals the stair hall when the Bone Warden awakens; the exit stays sealed until it falls
- Dais risers and balustrades are "low" obstacles: they stop walkers but not arrows, bats or sight lines

### Readability, interface and comfort
- Map screen (M / Tab): the rooms you have explored, drawn from their tiles, with symbols for doors, gates, shrines, chests, levers, keys, the exit and the boss, your position and the current objective. Undiscovered secrets stay off the map
- Objectives worked out from the run (keys, doors, flags), announced on the HUD when they change
- Boss health bar with a trail that shows each chunk of damage
- A chevron beside the knight points to where each hit came from (8 directions)
- "Game saved" confirmation after praying at a shrine
- Columns, statues, racks and other tall props fade while an actor stands behind them; lintels and arches over doorways do the same
- F3 debug view: solid cells, collision shapes, hitboxes and hurtboxes, ground anchors, enemy AI states and paths, FPS
- Key remapping for keyboard and gamepad, with swaps instead of conflicts; saved with the settings
- Options for screen shake (Full / Low / Off) and reduced flashing (no blinking or pulsing, softer hit flashes)
- The interaction prompt shows the key actually bound to Interact

### Audio
- Room ambience loops: draughts and drips in the cells, running water in the cistern, hollow wind in the hall, a still hum in the vault, gusts and birds at the gate
- Boss music for the Bone Warden's fight
- Footsteps by floor: stone, muffled on carpets and bridges, gritty on earth

### Readability fixes from the value audit
- The knight carries a soft light, so the player stands out from every floor (grayscale audit: 2/5 rooms passed before, 5/5 after)
- The vault's gold-key chest has gold straps and bands and stands between the dais candelabras (3 % → 30 % of its pixels separated)
- Bats re-valued after four schemes were measured, so they read against the lit cistern water
- `docs/VALUE_AUDIT.md`: method, evidence log and the remaining weak results

### Documentation and checks
- Style guide rewritten to the handbook's template (`docs/ART_STYLE.md`); quality rubric with evidence (`docs/RUBRIC.md`)
- `test_assets` now rejects any sprite pixel outside the 50-colour palette
- New screenshots of every room, the boss fight, the map, the menus and the remapping panel
- 1,317 automated checks in 10 suites

### Player
- Two-hit sword combo with anticipation, active and recovery frames read from the sprite sheet
- Dodge roll with invulnerability frames, input buffering and cancel windows
- Footsteps and dust

### Enemies
- A role for every enemy: slime (pressure), crimson slime (controller, acid puddles), skeleton (bruiser), skeleton archer (zoner), bat (flanker), Bone Warden (boss)
- Readable state machine (idle, notice, chase, telegraph, attack, recover); every attack is telegraphed by pose, a glint and a sound
- Wake-up grace, separation, archers that only shoot when visible and in line of sight

## [1.0.0] — 2026-12-14

The original game.

- 8-way movement, directional sword swing with hit-stop, knockback and invulnerability frames
- Slimes (green, crimson) and skeletons; coins, hearts, iron and gold keys, chests, locked doors, a cleared-room gate and an exit stairway
- One connected fortress of five rooms with architectural tiles, props and lighting
- Main menu, options, controls, pause menu, HUD, Game Over and Victory screens; 24 sound effects and 4 music tracks
- 698 automated checks in 7 headless test suites
