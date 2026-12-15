# Dungeonbound 2.0 — Style Guide

This is the visual contract every asset follows. It uses the field list of the
handbook's project style-guide template (ch. 35). `docs/DESIGN.md` is the
matching game-design contract.

All art is **original**. The scripts in `tools/art/` generate it from
hand-placed pixel grids and small drawing routines; no asset is downloaded or
traced. Regenerate everything with:

```bash
python3 tools/art/build_all.py        # 127 images, 14 SpriteFrames, docs/ASSETS.md
```

## Summary (handbook ch. 35)

| Field | Decision |
|---|---|
| Target render resolution | **640x360** logical viewport. Window 1280x720 (2x) by default. `stretch/mode = viewport`, `scale_mode = integer`, so the image is shown at 1x, 2x, 3x (1080p) or 4x (1440p) and never at a fraction. |
| Pixel scale | One art pixel is one viewport pixel (3x3 screen pixels at 1080p). Characters, props and tiles are never scaled or rotated. Every direction is drawn: 4 for characters, 8 for the damage marker, 16 for arrows. |
| Tile grid | **16x16**. Multi-tile structures: wall bands (a cap row and two face rows), 2-tile wall carvings, 1x3 columns, 2x2 doors, 2-tile statues and stands. |
| Character scale | Humanoids: a 16x24 body in a 32x32 frame, about 1.5 tiles tall. Slimes and bats: 24x24 frames. Bone Warden: 64x64 (about 3.5 tiles tall). Collision footprints are small boxes at the feet; see "Scale and collision". |
| Perspective | High-angle three-quarter top-down. Floors are seen from above. Walls show a top and their south face, and objects show a front face and a top. Everything on the ground is y-sorted by its feet. |
| Outline rules | 1 px outline in the outline colour `0`, 4-connected, on characters, enemies, items, props and smoke. Light effects (slashes, sparks, sparkles, dust) and tiles have no outline. |
| Palette | One 50-colour palette in 11 ramps (`docs/PALETTE.md`). Crimson and gold are reserved for the knight, danger and rewards; teal for water and daylight; arcane purple for magic and bats. |
| Lighting | Sprites are shaded from the **top-left**. In game: a dark violet ambient (`CanvasModulate` 0.36, 0.32, 0.47) with warm point lights in 6 hard bands. The knight carries a soft light. Shadows lean cool and violet. Flames, daylight and treasure glow are the only emissive accents. |
| Detail density | Detail goes on actors, interactables and landmarks (niches, altar, dais, stair). Floors are low-contrast with sparse detail. Props stand against walls, never in the fighting space. |
| Animation timing | Per-frame durations stored in SpriteFrames and read by the game code (startup, active, recovery). Enemy tells last 0.35–0.7 s; see "Animation timing". |
| Pivot rules | The pivot is the ground point. 32x32 humanoids: feet at (16, 28), sprite offset (0, -12). The bat floats 10 px above its shadow; the Warden's feet are at (32, 62). One fixed cell size per sheet; frames are never trimmed. |
| Environment language | Sun temple → fortress → prison. Masonry ages towards the dawn; one kit of wall bands, doorways, columns, daises and carvings (`docs/WORLD.md`). |
| Godot import | Nearest filter (project default), lossless compression, no mipmaps, 2D transforms and vertices snapped to pixels. Sheets on a strict grid with no padding; `snake_case` names. |
| Review standard | Native size, grayscale and squint (`docs/VALUE_AUDIT.md`), silhouette, motion in game, gameplay tests, and the 1–5 rubric (`docs/RUBRIC.md`). |

## Scale and collision

| Actor | Frame | Visible size | Body (world collision) | Hurtbox |
|---|---|---|---|---|
| Knight | 32x32 | 16x24 | 10x6 at the feet | 10x18 |
| Skeleton, archer | 32x32 | 14x24 | 10x6 | 12x20 |
| Slime (green, crimson) | 24x24 | 16x13 | 12x6 | 16x12 |
| Bat | 24x24 | up to 23x16 in flight | circle r 4 at its shadow | 16x12 |
| Bone Warden | 64x64 | 38x47 | 26x10 | 30x40 |

Bodies are deliberately smaller than the art, so actors slide past column
edges instead of catching on them. Hurtboxes cover the torso and head (the
readable part of the silhouette). Hitboxes are live only on contact frames, and
`F3` draws all three.

## Palette

The 50 colours, their ramps and hex values are in `docs/PALETTE.md`
(`docs/palette.png`, `Resources/dungeonbound_palette.gpl`). No colour outside
the palette appears in any sprite sheet: `test_assets` checks every pixel of
every PNG in `Assets/Sprites`. The only exceptions are the light textures and
the vignette mask, which are one colour with alpha.

| Ramp | Used for |
|---|---|
| Outline `0` | the only outline colour |
| Stone 1–9 | walls, floors, UI frames, smoke (cool violet greys) |
| Steel A–E | the knight's armour, iron keys and doors, blades |
| Crimson F–J | the knight's plume and tabard, hearts, damage, the crimson slime |
| Wood K–P | leather, doors, crates, chests |
| Ember Q–U | gold, coins, fire, torchlight, UI highlights |
| Moss V–Z | green slimes, moss |
| Bone b–e | skeletons, the Warden, parchment |
| Skin f–h | the knight's face |
| Arcane i–l | bats, magic, deep shadow accents |
| Teal m–p | water, daylight at the exit |

Rules: use 3–5 tones per material; shadows shift cool and violet, highlights
shift warm; never skip more than one ramp step between neighbouring shading
bands. Ordered (Bayer) dithering only on light textures and large environment
surfaces.

## Values and contrast

The value audit (`docs/VALUE_AUDIT.md`) checks the rules below on real frames.

- The knight must stand out from every floor in grayscale. That is why the
  knight carries a soft light (all five rooms pass).
- Enemies need value contrast inside the sprite as well as an outline: a light
  body against dark parts, or the reverse. Hue alone is not enough (the bat
  fix).
- A room's goal is the brightest object in its area. The vault's gold-key chest
  is gold on dark wood and stands between two candelabras.
- Contrast is a budget. Decorative floors stay low-contrast; the vault's marble
  checkerboard breaks this rule and is logged as the next fix.
- Emphasis is rare: only shrines (once lit), flames, keys, coins and the exit
  glow.

## Animation timing

The game reads frame timing from the SpriteFrames resources. A swing is live
exactly while its contact frames are on screen, so changing a duration in
`tools/art/build_all.py` changes both the look and the hit window.

| Animation | Frames | Timing | Notes |
|---|---|---|---|
| Knight idle | 4 | 4 fps | breathing bob |
| Knight walk | 4 | 8 fps | contact, step, contact, step; speed matched to movement |
| Knight slash | 5 | 70, 40, 40, 70, 80 ms | anticipation, smear (live), contact (live), follow-through, recover |
| Knight back-slash | 5 | 90, 40, 50, 100, 120 ms | the second hit of the combo, heavier |
| Knight dodge roll | 5 | 40, 70, 70, 70, 70 ms | invulnerable on the three tumble frames |
| Knight hurt | 2 | 10 fps | white flash, red recoil |
| Knight death | 6 | 7 fps | holds the last frame |
| Slime tell → hop | 3 + 6 | 100/120/130 ms, then 10 fps | 0.35 s squash; moves only on frames 1–4 |
| Skeleton attack | 4 | 400, 40, 120, 500 ms | 0.4 s wind-up with glint and rattle; live 0.40–0.56 s; 0.5 s recovery |
| Archer draw → shoot | 3 + 2 | 150, 200, 250 + 100, 300 ms | 0.6 s draw with a creak and an aim line |
| Bat screech → swoop | 2 + 2 | 10 fps, then 12 fps | 0.35 s tell |
| Warden sweep | 5 | 600, 50, 120, 250, 350 ms | 0.6 s chamber with glint |
| Warden slam | 5 | 700, 50, 200, 450, 250 ms | the long "stuck" frame is the punish window |
| Alert "!" | 4 | 60, 340, 100, 100 ms | above an enemy that noticed the knight |

Rules: key poses first (anticipation, contact, recovery), then breakdowns.
Wind-ups are longer than strikes. Smear frames replace in-between frames for
fast swings. Loops never repeat their first frame at the end.

## Pivots and sheets

- Transparent PNG on a strict grid: no gaps, borders, labels or padding. One
  cell size per sheet. Frames are read left to right.
- Directional sheets use rows in this order: **down, up, left, right**.
- Pivot = ground point. In Godot: `AnimatedSprite2D`, `centered = true`, with
  an offset that puts the ground point on the node's origin (knight and
  skeletons (0, -12), slimes (0, -10), bat (0, -16) including its flight
  height, Warden (0, -30)).
- Overhead pieces (lintels, arches) sort by a tile `y_sort_origin` (40 for
  lintels, 24 for arches), so the knight walks under them.
- `docs/ASSETS.md` (generated) lists every sheet, its cell size, frame order,
  timing and pivot. SpriteFrames are generated into `Resources/SpriteFrames/`.

### Allowed exceptions to "never scale"

- Ground shadows are soft blobs stretched to fit the object (for example the
  Warden's 2.6 x 2).
- The Game Over and Victory screens show the knight at exactly 2x.
- HUD hearts, key rows and the coin counter pop to 1.2–1.6x and settle back
  over 0.25 s when they change.
- Light textures are drawn at any size; they are light, not pixel art.

## Environment language

The building is one sun temple that became a fortress and then a prison. The
lower levels are newer and the masonry gets older on the way to the dawn:
rough-hewn → brick → ashlar → ancient ashlar, and cobbles → flagstones →
temple slabs and marble → worn slabs with earth. One kit is used everywhere:
wall bands with autotiled tops, doorways with lintels or round arches,
columns, piers and buttresses, daises with risers and balustrades, and 2-tile
wall carvings (skull niches, candle and urn niches, sun reliefs, arrow slits,
chains, cracks, roots). Damage follows the story: collapsed ends where the
roof came down, fallen columns, flooding in the cistern, roots and earth at the
gate. See `docs/WORLD.md`.

## Godot import

| Setting | Value |
|---|---|
| Texture filter | `default_texture_filter = 0` (Nearest), never linear |
| Compression | `compress/mode = 0` (lossless), no mipmaps |
| Snapping | `snap_2d_transforms_to_pixel` and `snap_2d_vertices_to_pixel` on |
| Stretch | `viewport`, integer scale |
| Atlases | one PNG per animation; Godot slices it by cell size, so no padding is needed |
| Naming | `snake_case` files `<subject>_<action>.png`; animations `<action>_<direction>` or `<action>` |

## Review standard

An asset is approved only after it works in the game:

1. **Native size**: a screenshot at 640x360, viewed at 1x and 2x.
2. **Grayscale and squint**: `tests/shots/value_audit.gd` with
   `tools/value_audit.py`. The knight, enemies and goals must pass, or the
   failure is logged with a next action.
3. **Silhouette**: the first hurt frame is the pose filled with one flat colour
   (`Canvas.silhouette()`), so every pose must read as a solid shape.
4. **Motion in game**: timing and contact frames checked by the automated
   suites (`test_player_movement`, `test_sword_combat`, `test_enemies_v2`).
5. **Gameplay fit**: hitboxes, hurtboxes and footprints checked with `F3`.
6. **Score**: the 1–5 rubric in `docs/RUBRIC.md`. A 1 or 2 in a critical
   category blocks the asset.
