# Dungeonbound 2.0 — Game Design Brief

Version 2.0.0 reworks the game around *2D Pixel Art, Animation and Top-Down
Game Design Handbook*. This file is the design contract for that version. It
follows the handbook's templates: the one-page brief (61.1), pillars (37.2),
the combat contract (45.1), the enemy sheet (61.3) and the room sheet (61.2).
`docs/ART_STYLE.md` is the matching visual contract (handbook ch. 35).

## 1. One-page brief

| Field | Decision |
|---|---|
| Working title | Dungeonbound |
| Genre and camera | Real-time action dungeon crawler; high-angle (three-quarter) top-down view, 640x360 viewport, 16x16 tiles |
| Player fantasy | A lone knight wakes in the cells under a ruined sun temple and fights their way up to the dawn |
| Promise | *Read what each enemy is about to do, and win close fights through spacing, dodging and timing.* |
| Core loop | Explore a room, read the threats, fight with sword and dodge, get the reward (key, coins, heart), unlock the next gate, rest at a shrine |
| Primary verbs | move, attack (2-hit combo), dodge roll, interact (read, open, pull, pray) |
| Pressure | enemy roles that each punish a different habit; limited hearts; checkpoints only at shrines |
| Reward | progress through gates, the story the rooms tell, coins, extra heart containers, mastery of the enemy roles |
| Movement model | Free 8-way movement with normalised diagonals; 4-way facing |
| Combat model | Melee, cardinal attack direction, readable startup/active/recovery on both sides |
| World structure | One handcrafted, connected fortress (linear critical path with an optional room, a secret and a shortcut) |
| Progression | Key gates (iron, gold), a cleared-room gate, an arena gate for the boss, a lever shortcut, heart containers |
| Platform and controls | Desktop; keyboard, mouse or gamepad; every action can be remapped |
| Visual and audio identity | Dark violet stone lit by pools of warm fire; the knight carries a soft light so the player always reads first (`docs/VALUE_AUDIT.md`); crimson and gold reserved for the player, danger and rewards; each region has its own masonry, palette accent and ambient sound |
| What makes it distinct | Every room is a believable part of one building, and every enemy is a different question the player has to answer |

## 2. Design pillars

| Pillar | Design consequence |
|---|---|
| **Readable commitment.** Every attack, the player's and the enemies', has a visible wind-up, a short active window and a recovery. | Telegraph poses, sounds and glints; hitboxes live only on contact frames; recovery windows that can be punished; no unannounced damage |
| **A place with a history.** Every room shows what it was built for and what happened to it. | Room roles and story props; masonry that ages towards the dawn; lore tablets with short evidence instead of exposition |
| **Learn, test, combine.** Each new threat is met alone in a safe-ish space before it is mixed with others. | Encounter order: teach → test → combine → remix (handbook 48.1) |
| **Always know where you are.** | Landmarks per room, a map screen, a current objective, consistent door and gate language |

## 3. Combat contract (handbook 45.1)

| Question | Decision |
|---|---|
| Facing | Last movement direction, snapped to 4 directions; a held direction re-aims an attack at the moment it starts |
| Attack direction | Cardinal (up, down, left, right) |
| Range | A short arc in front of the knight (about 1.5 tiles) |
| Combo | Slash → back-slash. Pressing attack during the first swing's combo window chains the second swing |
| Phases | Slash: startup 0.07 s, active 0.07–0.15 s, recovery to 0.30 s. Back-slash: startup 0.09 s, active 0.09–0.18 s, recovery to 0.40 s |
| Commitment | No movement during a swing (a small lunge is built in). A dodge cancels the recovery of either swing, but not its startup |
| Dodge | Roll 0.32 s at 190 px/s. Invulnerable 0.04–0.25 s (tumble frames 1–3). Rolls through enemies but not through walls, water or props. 0.35 s cooldown. Attack and dodge input is buffered for 0.15 s |
| Invulnerability | 1.0 s of blinking after taking a hit; dodge i-frames as above |
| Hit response | The knight is knocked back away from the source and stunned for 0.22 s. Enemies flinch unless they are armoured mid-attack (Bone Warden) |
| Resources | None besides hearts; the dodge has a cooldown instead of stamina |
| Feedback | Hit spark, 45 ms hit-stop, small screen shake (scaled by the Screen shake option), white hurt flash (can be reduced with the Flashing effects option), distinct sounds per hit type, damage direction marker on the HUD |

## 4. Enemy roster by role (handbook 44.1, 61.3)

| Enemy | Role | Habit it punishes | Tell | Active / recovery | Counterplay |
|---|---|---|---|---|---|
| Slime | Chaser | Standing still | Squashes down for 0.35 s before each hop | Contact damage during the hop; lands and rests 0.5 s | Sidestep the hop, hit it while it rests |
| Crimson slime | Controller | Fighting in one spot | Glows before landing | Every landing leaves an acid puddle for 3 s (1 damage) | Keep moving, kill it fast, fight away from puddles |
| Skeleton | Bruiser | Careless proximity | Raises its blade for 0.4 s with an eye glint and a bone rattle | Lunging slash, 0.16 s active, then 0.5 s recovery | Dodge through or back off, punish the recovery |
| Skeleton archer | Zoner | Staying in open lanes | Draws the bow for 0.6 s with a creak; a faint aim line shows the shot | One arrow at 170 px/s; arrows stop at walls and columns | Use columns as cover, close the distance (it backs away when you are near) |
| Bat | Flanker | Tunnel vision | Hovers and screeches for 0.35 s | Swoops in a straight line (contact damage), then flutters away | Step aside, hit it as it passes or while it climbs; it flies over water |
| Bone Warden (boss) | Elite | Everything learned so far | Sweep: blade drawn back 0.6 s with a large glint. Slam: rises 0.7 s, dust ring marks the area | Sweep covers a wide arc; slam sends a shockwave ring; at half health it calls two skeletons | Dodge through the sweep, step outside the ring, punish the long recoveries |

Fairness rules (handbook 43.3, 44.3):

- When a room wakes up its enemies wait 0.6 s before acting, and no enemy spawns on top of the player.
- Archers only shoot while they are on screen.
- Enemies steer apart so they do not stack into one unreadable mass.
- Enemy hitboxes match their weapon pose; telegraphs are both visible and audible.

## 5. Rooms (handbook 42.1, 61.2)

| Room | Role | Enters from / notices first | Threats (in teaching order) | Landmark | After completion |
|---|---|---|---|---|---|
| The Forgotten Cells | Story + tutorial, safe | The broken bars of the knight's own cell | Training dummy (teach attack); one slime at the guard post (test attack and dodge) | Row of barred cells, the guard-room arch | Shrine 1 in the guard room is the first checkpoint |
| Flooded Cistern | Combat arena + optional puzzle | Steps down from the corridor; the water channel | Slimes (test), crimson slimes in the flooded corners (teach controller), bats over the channel (teach flanker) | The channel and its three bridges | The Iron Key appears on the landing. In the storeroom, three sun braziers lit so they burn together reveal a heart container |
| Hall of Bones | Combat arena (pillar field) + shortcut | The long nave and its colonnades | A skeleton alone by the landing from the cistern (teach bruiser), archers on the apse dais (teach zoner, columns as cover), a mixed group in the west before the vault gate (combine) | The altar apse, the collapsed east end | Gate to the vault rises; a lever at the foot of the forgotten stair behind the ossuary opens the shortcut down to the cells; a cracked wall hides a secret alcove |
| Treasure Vault | Reward room, safe | The dais with the ornate chest | None | Octagonal reliquary | Shrine 2; the Gold Key |
| Gate of Dawn: antechamber | Transition room | The grand staircase beyond the columns | Skeleton + archer + crimson slime (remix) | Daylight on the stairs | Shrine 3, right before the boss |
| Gate of Dawn: stair hall | Boss arena | The Bone Warden at the top of the stairs | The Bone Warden | Light shafts, the exit | The arena gate opens, the seal on the exit breaks |

## 6. Saving, checkpoints and failure (handbook 48.3, 54)

- Praying at a shrine (E) heals the knight to full and saves the game. This is the only save trigger, and the HUD confirms it ("Game saved").
- The save is one JSON file (`user://savegame.json`) with a format version, stable IDs for every persistent object (`<room id>/<node name>`), the last shrine, hearts, coins, keys, statistics and world flags. It is written atomically (temporary file, then rename). Unreadable or newer-format files are ignored with a notice.
- On death the *You Fell* screen offers **Rise at the shrine**: the world returns to the state of the last save. Rooms cleared before the save stay cleared; bosses stay defeated.
- The main menu offers **Continue** when a save exists.

## 7. Interaction (handbook 46)

- One interaction key (E / gamepad Y) for every object: read, open, pull, pray, light. (Tutorial placards are the exception: they show their text as soon as the knight stands next to them, because they teach the keys.)
- A prompt appears only above the nearest object the knight is facing or standing next to; it says what will happen ("Read", "Open", "Pull", "Pray").
- A failed interaction says why ("Locked: needs the Gold Key", "The lever is stuck from this side").

## 8. Accessibility and comfort (handbook 57)

- Every action can be remapped (keyboard and gamepad), and the bindings are saved.
- Screen shake: Off / Low / Full. Flashing effects: On / Reduced.
- Danger is never shown by colour alone: telegraphs also have a pose change, a glint and a sound.
