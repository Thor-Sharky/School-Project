# The World of Dungeonbound

![The whole fortress](screenshots/map.png)

*The whole fortress, rendered by `tools/render_map.gd` (104 x 96 tiles).*

## The place

Dungeonbound takes place in one building: an old **sun temple** that later
became a fortress and a prison. The knight wakes in its lowest, newest level
and climbs up through older and older parts until the temple's original
entrance lets in the dawn.

Every room is cut from the same map (`tools/rooms/make_layouts.py`). The five
gameplay rooms are rectangles laid over that map. Their borders sit inside
doorways and corridors, so walls, floors and corridors run on without a seam
from one room into the next.

```
 +--------------------+---------------------------+
 |  Treasure Vault    |  Gate of Dawn        EXIT |   oldest: the temple
 |  (reliquary)       |  (entrance, stairs)       |
 +------gate----------+------------gold door------+
 |  Hall of Bones (processional nave -> ossuary)  |   temple, reused
 +-------------------------------iron door--------+
 |  Forgotten Cells   ->   Flooded Cistern        |   newest: prison and waterworks
 +--------------------+---------------------------+
```

## Route

1. **The Forgotten Cells** (start). The knight's cell has broken bars. A
   corridor runs past the other cells. An arched doorway leads down into the
   guard room (training dummy, weapon racks, armour stands, a table) and the
   first **sun shrine**.
2. A fortified corridor runs east past a guard post (one slime: the first
   test) into the **Flooded Cistern**. Clear its slimes and the **Iron Key**
   appears on the landing. Optional: the storeroom's three sun braziers, lit
   so they burn together, reveal a heart container.
3. The iron door at the top of the landing opens onto a stair up into the
   **Hall of Bones**. Defeat its skeletons and the gate in the west transept
   rises. A lever at the foot of a forgotten stair behind the ossuary opens a
   **shortcut** back down to the cells, and a cracked wall hides an alcove.
4. The gate leads to the **Treasure Vault**, a safe room with the second
   shrine. The gold-banded chest on the dais holds the **Gold Key**.
5. Back through the hall: the gold door in the east transept opens into the
   **Gate of Dawn**. A last shrine waits in the east chapel. At the top of the
   grand staircase the **Bone Warden** wakes, a ward seals the stair hall, and
   the exit opens only when it falls.

## Architectural language

One set of building parts is used everywhere. Each part of the fortress uses
its own material and its own state of repair:

| Element | Where it appears |
|---|---|
| Wall bands: a cap row and two face rows, with continuous autotiled tops | everywhere; the masonry style changes with age |
| Masonry: rough-hewn → brick → ashlar → ancient ashlar | cells → cistern → hall and vault → gate |
| Floors: cobbles → flagstones → temple slabs and marble → worn slabs with earth | the same progression |
| Doorways: a lintel over a door, or a round arch drawn above the player | doors, the guard-room arch, the east shrine of the gate |
| Columns, piers and buttresses | colonnades in the hall, brick piers in the cistern, buttresses in the stair hall |
| Raised platforms: dais, riser, balustrades, steps | vault reliquary, hall apse, landings, stair hall |
| Wall carvings (2 tiles tall) | skull niches (ossuary), candle and urn niches, sun reliefs, pilasters, arrow slits, chains, barred windows, spouts, cracks, roots |
| Light | torches and braziers in the lower levels; candelabras in the temple; shafts of daylight at the gate |

The deeper parts of the temple carry its sun motif (reliefs, inlays and the
altar). The lower levels add the occupiers' things: bars, chains, weapon racks,
barrels and straw.

## Rooms and their purpose

| Room | Purpose | Layout | Story details |
|---|---|---|---|
| Forgotten Cells | prison | a row of 5 cells off a long corridor; the guard room below it through an arch; a closet; a fortified corridor and guard post to the east | broken bars in the start cell, straw bedding, buckets, chains; armour, weapon racks and a training dummy in the guard room; a collapsed stair in the west |
| Flooded Cistern | waterworks and storage | a landing with steps down into a pillared hall; a water channel crossed by 3 bridges; a pond in the flooded corner; a service corridor to a storeroom | brick piers, wall spouts feeding the channel, collapsed masonry in the NE corner, shelves, sacks and barrels in the storeroom |
| Hall of Bones | processional nave, now an ossuary | a 96-tile nave with two colonnades; two transepts (the gate and the gold door); an octagonal apse with a raised altar; small side chapels; a collapsed east end | skull niches along the walls, sarcophagi in the chapels, fallen and broken columns, rubble and cracks where the roof came down |
| Treasure Vault | reliquary; a safe reward room | an octagon around a dais with balustrades, two side alcoves, an entrance vestibule | marble and sun inlays, priest statues, the gold-banded chest on the dais between two candelabras |
| Gate of Dawn | the temple's original entrance; the boss arena | an antechamber with columns; a grand staircase between balustrades up to the exit; a small east shrine through an arch | the oldest, most weathered masonry, roots, earth and moss on the floor, shafts of daylight falling down the stairs, the Bone Warden waiting at the top |

## Composition rules

These rules were followed when the rooms were laid out, and the checks named
below enforce them:

- **Space to fight.** Every combat room keeps a large open floor in the
  middle: the nave, the cistern hall, the vault ring and the antechamber.
  Props stand against walls, between columns or in side rooms.
- **Nothing blocks the way.** Solid props never stand in a passage.
  `make_layouts.py` refuses to write the map if any entity or decor is placed
  off the floor or on top of another. `test_dungeon` flood-fills the map and
  checks that every room, enemy, pickup, chest, sign and door can be reached.
- **Interesting entrances.** Each room is entered through a feature: a stair
  landing, a transept, a vestibule or an arch, never a bare gap in a wall.
- **Off-centre focal points.** The altar sits in an apse at the side of the
  hall, the key spawns on the cistern landing and the exit is at the top of
  the stairs. Each room has a direction rather than everything in its centre.
- **Readable depth.** Lintels and arches are drawn on a y-sorted Overhead
  layer, so the knight walks *under* them.

## What changed in version 2

The map is the same building; v2 changed what happens in it (see
`docs/DESIGN.md` for the reasons):

- **Encounters teach, test, combine and remix.** One slime at the guard post,
  then the cistern's slimes, crimson slimes and bats; a lone skeleton in the
  hall before the archers and the mixed group; a remix in the antechamber; the
  boss last. The vault has no enemies.
- **Shrines** in the cells, the vault and the gate are the only save points.
- **A shortcut**: the forgotten stair from the hall down to the cells,
  opened by a lever from the hall's side only.
- **An optional puzzle** (storeroom braziers) and **a secret** (the cracked
  wall).
- **The boss arena**: an arena seal closes the stair hall when the Bone
  Warden wakes.
- **Low obstacles**: dais risers and balustrades stop walkers but not arrows,
  bats or the knight's view.
- **Value fixes** from the grayscale audit (`docs/VALUE_AUDIT.md`): the dais
  candelabras now flank the gold-key chest, so the vault's goal stands in a
  pool of light.

## The first redesign (version 1.0.0)

The first version of the dungeon was five separate rectangles with the same
3-row walls, symmetric 2x3 pillar blocks, a rug in the middle and props spread
evenly around. Doorways were plain gaps, and nothing said what any room had
been used for. The redesign replaced all of that with the single map described
above, added the architectural tile set and 18 new prop scenes (columns,
fallen columns, rubble, weapon racks, armour stands, shelves, altar,
sarcophagus, statues, bars, light shafts...), and gave every room a story and
a purpose.

## Editing the map

```bash
python3 tools/rooms/make_layouts.py       # validates and writes layouts.json + preview.txt
godot --headless --path . -s res://tools/build_dungeon.gd
tools/run_tests.sh test_dungeon test_progression
```

`tools/rooms/preview.txt` is a text view of the whole map. To render the
fortress as a picture, run:

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/render_map.gd -- out=map.png labels=1
```
