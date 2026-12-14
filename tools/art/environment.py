"""Dungeon tileset (16x16) and environment props.

Tileset atlas layout (16 columns):
  row 0  floor variants (0-5 plain, 6-7 cracked, 8-9 mossy)
  row 1  the same floors with a wall shadow along the top edge
  row 2  wall face, upper brick course   (col = variant*4 + edge mask)
  row 3  wall face, lower brick course   (edge mask: 1 = open west, 2 = open east)
  rows 4-6  wall tops: 47 blob-autotile shapes (see wall_top_map)
  row 7  floor decor overlays
  row 8  rug 9-slice
  rows 9-14   wall faces in the other masonry styles (rough, ashlar, ancient)
  rows 15-19  floor finishes (cobble, temple, marble, worn, earth; 0-5 plain,
              8-13 with a wall shadow)
  row 20  stairs (0-3), dais top (4-7) + shadowed (8-11), bridge deck (12-15)
  row 21  dais riser          row 22  balustrade (16 masks)
  rows 23-26  water, 16 masks x 4 animation frames
  row 27  stone inlay (16 masks)    rows 28-29  wall-face details (upper/lower)
  row 30  arches over passages      row 31  more floor decor
(see architecture.py for the redesign tiles)
A JSON map (Resources/Tilesets/tile_map.json) tells the Godot room builder
which atlas cell to use for every case.
"""
import math

from canvas import Canvas, BAYER4, rng

T = 16
N, E, S, W, NE, SE, SW, NW = 1, 2, 4, 8, 16, 32, 64, 128


# ------------------------------------------------------------------ floors
def floor_tile(variant, seed):
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "3")
    splits = {0: [], 1: ["h"], 2: ["v"], 3: ["h", "v"], 4: [], 5: ["h"]}[variant % 6]
    slabs = [(0, 0, 16, 16)]
    if "h" in splits:
        slabs = [(x, y, w, 8) for (x, y, w, h) in slabs for y in (0, 8)]
    if "v" in splits:
        slabs = [(x, y, 8, h) for (x, y, w, h) in slabs for x in (0, 8)]
    for (x, y, w, h) in slabs:
        # mortar on the right & bottom edge of every slab
        c.hline(x, x + w - 1, y + h - 1, "2")
        c.vline(x + w - 1, y, y + h - 1, "2")
        # bevel highlight on the top/left edge (light from top-left)
        c.hline(x, x + w - 2, y, "4")
        c.vline(x, y, y + h - 2, "4")
        # a darker inner shade along the bottom
        if h > 4:
            c.hline(x + 1, x + w - 2, y + h - 2, "3")
    # sparse grit
    for _ in range(r.randint(3, 7)):
        x, y = r.randint(1, 14), r.randint(1, 14)
        if c.get(x, y) == "3":
            c.set(x, y, r.choice(["2", "4", "4"]))
    if variant == 4:   # chipped corner
        c.set(r.randint(2, 12), r.randint(2, 12), "2")
        c.set(r.randint(2, 12), r.randint(2, 12), "5")
    return c


def cracked(c, seed):
    r = rng(seed)
    x, y = r.randint(3, 12), r.randint(2, 5)
    for _ in range(r.randint(7, 11)):
        c.set(x, y, "1")
        if r.random() < 0.5:
            c.set(x + 1, y, "2")
        x += r.choice([-1, 0, 1])
        y += 1
        if y > 14:
            break
    return c


def mossy(c, seed):
    r = rng(seed)
    for _ in range(3):
        cx, cy = r.randint(2, 13), r.randint(2, 13)
        for _ in range(r.randint(5, 9)):
            x, y = cx + r.randint(-2, 2), cy + r.randint(-2, 2)
            c.set(x, y, r.choice(["W", "W", "X", "V"]))
    return c


def with_top_shadow(c):
    out = c.copy()
    for y in range(5):
        for x in range(T):
            amount = [2, 1, 1, 1, 1][y]
            if y >= 2 and BAYER4[y % 4][x % 4] / 16.0 > (0.75 - (y - 2) * 0.3):
                continue
            ch = out.get(x, y)
            out.set(x, y, {"3": "2", "4": "3", "2": "1", "5": "4"}.get(ch, ch)
                    if amount == 1 else {"3": "1", "4": "2", "2": "1", "5": "3"}.get(ch, ch))
    return out


# ------------------------------------------------------------------- walls
def face_tile(course, edge, variant, seed):
    """course 0 = upper bricks (under the cap), 1 = lower bricks (meets floor)."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "2")      # mortar
    # bricks: 4px rows (3px brick + 1px mortar), staggered
    for row in range(4):
        y0 = row * 4
        offset = 0 if (row + course * 4) % 2 == 0 else 4
        for bx in range(-8, 16, 8):
            x0 = bx + offset
            for y in range(y0, y0 + 3):
                for x in range(x0, x0 + 7):
                    if 0 <= x < T:
                        c.set(x, y, "4")
            for x in range(x0, x0 + 7):
                if 0 <= x < T:
                    c.set(x, y0, "5")                 # brick top highlight
            if 0 <= x0 + 6 < T:
                c.vline(x0 + 6, y0 + 1, y0 + 2, "3")  # brick right shade
            if r.random() < 0.18 and 0 <= x0 + 2 < T:
                c.set(x0 + 2 + r.randint(0, 2), y0 + 1, "3")   # pitting
    if course == 0:
        c.hline(0, 15, 0, "6")       # lip where the wall top meets the face
        c.hline(0, 15, 1, "4")
    else:
        c.hline(0, 15, 14, "2")      # dark base where the wall meets the floor
        c.hline(0, 15, 15, "1")
    if variant == 3:                 # mossy
        for _ in range(10):
            x = r.randint(0, 15)
            y = r.randint(8, 15) if course == 1 else r.randint(0, 6)
            c.set(x, y, r.choice(["W", "X", "V"]))
    if variant == 2:                 # cracked
        x = r.randint(4, 11)
        for y in range(2, 14):
            c.set(x, y, "1")
            x += r.choice([-1, 0, 0, 1])
    if edge & 1:   # open to the west: lit corner
        c.vline(0, 0, 15, "5")
        c.vline(1, 0, 15, "3")
    if edge & 2:   # open to the east: shadowed corner
        c.vline(15, 0, 15, "1")
        c.vline(14, 0, 15, "2")
    return c


def canonical_mask(m):
    """Blob reduction: a diagonal only matters if both adjacent sides are walls."""
    for diag, a, b in ((NE, N, E), (SE, S, E), (SW, S, W), (NW, N, W)):
        if m & diag and not (m & a and m & b):
            m &= ~diag
    return m


def wall_top(mask):
    """Dark wall cap seen from above; bevelled rims face open floor."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "2")
    for y in range(T):
        for x in range(T):
            if (x * 7 + y * 13) % 11 == 0:
                c.set(x, y, "3")
    is_wall = lambda bit: bool(mask & bit)
    if not is_wall(N):
        c.hline(0, 15, 0, "6")
        c.hline(0, 15, 1, "4")
    if not is_wall(W):
        c.vline(0, 0, 15, "5")
        c.vline(1, 0, 15, "4")
    if not is_wall(E):
        c.vline(15, 0, 15, "1")
        c.vline(14, 0, 15, "3")
    if not is_wall(S):
        c.hline(0, 15, 15, "1")
        c.hline(0, 15, 14, "3")
    # outer corner pixels
    if not is_wall(N) and not is_wall(W):
        c.set(0, 0, "4")
    # inner corners (diagonal open, both sides wall)
    if is_wall(N) and is_wall(W) and not is_wall(NW):
        c.set(0, 0, "5"); c.set(1, 0, "4"); c.set(0, 1, "4")
    if is_wall(N) and is_wall(E) and not is_wall(NE):
        c.set(15, 0, "4"); c.set(14, 0, "3"); c.set(15, 1, "1")
    if is_wall(S) and is_wall(W) and not is_wall(SW):
        c.set(0, 15, "4"); c.set(0, 14, "4"); c.set(1, 15, "3")
    if is_wall(S) and is_wall(E) and not is_wall(SE):
        c.set(15, 15, "1"); c.set(14, 15, "3"); c.set(15, 14, "3")
    return c


# ------------------------------------------------------------------- decor
def decor_tiles():
    tiles = {}
    c = Canvas(T, T)   # bones
    c.line(3, 10, 9, 7, "d"); c.line(3, 11, 9, 8, "c")
    c.set(2, 10, "e"); c.set(2, 11, "d"); c.set(10, 7, "e"); c.set(10, 8, "d")
    c.line(8, 12, 12, 13, "d"); c.set(13, 13, "e"); c.set(7, 12, "e")
    tiles["bones"] = c.outlined()
    c = Canvas(T, T)   # skull
    c.ellipse(8, 8, 3.5, 3.0, "d")
    c.rect(6, 10, 5, 2, "d")
    c.set(6, 8, "0"); c.set(7, 8, "0"); c.set(9, 8, "0"); c.set(10, 8, "0")
    c.set(8, 10, "1"); c.set(6, 6, "e"); c.set(7, 6, "e")
    c.set(7, 11, "b"); c.set(9, 11, "b")
    tiles["skull"] = c.outlined()
    c = Canvas(T, T)   # puddle
    c.ellipse(8, 9, 6, 3, "n"); c.ellipse(7, 8.5, 4, 1.8, "o")
    c.set(5, 8, "p"); c.set(6, 8, "p")
    tiles["puddle"] = c
    c = Canvas(T, T)   # drain grate
    c.rect(2, 3, 12, 10, "1")
    for x in range(3, 13, 2):
        c.vline(x, 4, 11, "5")
    c.hline(2, 13, 3, "6"); c.hline(2, 13, 12, "4")
    tiles["grate"] = c.outlined()
    c = Canvas(T, T)   # rubble
    for (x, y, r_) in ((4, 10, 2), (9, 11, 2.5), (12, 8, 1.5), (6, 6, 1.2)):
        c.shaded_ellipse(x, y, r_, r_ * 0.8, ["3", "4", "5", "6"])
    tiles["rubble"] = c.outlined()
    c = Canvas(T, T)   # cobweb (top-left corner of a room)
    for k in range(0, 14, 3):
        c.line(0, k, k, 0, "6")
    c.line(0, 0, 13, 13, "7"); c.line(0, 0, 6, 15, "6"); c.line(0, 0, 15, 6, "6")
    tiles["cobweb_l"] = c.dissolve(0.12, 1)
    tiles["cobweb_r"] = tiles["cobweb_l"].flipped_h()
    c = Canvas(T, T)   # scattered coins decor (not collectible)
    for (x, y) in ((5, 10), (9, 11), (11, 9), (7, 12)):
        c.rect(x, y, 2, 1, "T"); c.set(x, y + 1, "R")
    tiles["gold_scatter"] = c
    return tiles


def rug_tiles():
    """9-slice crimson carpet with a gold border."""
    out = {}
    for name, (ox, oy) in {"nw": (0, 0), "n": (1, 0), "ne": (2, 0), "w": (0, 1),
                           "c": (1, 1), "e": (2, 1), "sw": (0, 2), "s": (1, 2),
                           "se": (2, 2)}.items():
        c = Canvas(T, T)
        c.rect(0, 0, T, T, "G")
        for y in range(T):
            for x in range(T):
                if (x + y) % 4 == 0:
                    c.set(x, y, "H")
                elif (x - y) % 8 == 0:
                    c.set(x, y, "F")
        if oy == 0:
            c.hline(0, 15, 0, "1"); c.hline(0, 15, 1, "S"); c.hline(0, 15, 2, "R")
        if oy == 2:
            c.hline(0, 15, 15, "1"); c.hline(0, 15, 14, "R"); c.hline(0, 15, 13, "S")
        if ox == 0:
            c.vline(0, 0, 15, "1"); c.vline(1, 0, 15, "S"); c.vline(2, 0, 15, "R")
        if ox == 2:
            c.vline(15, 0, 15, "1"); c.vline(14, 0, 15, "R"); c.vline(13, 0, 15, "S")
        if (ox, oy) in ((0, 0), (2, 0), (0, 2), (2, 2)):
            cx = 1 if ox == 0 else 14
            cy = 1 if oy == 0 else 14
            c.set(cx, cy, "T")
        out[name] = c
    return out


def top_shadow(c):
    """with_top_shadow for any material: darken one/two steps along each ramp."""
    from palette import shift
    out = c.copy()
    for y in range(5):
        for x in range(T):
            amount = [2, 1, 1, 1, 1][y]
            if y >= 2 and BAYER4[y % 4][x % 4] / 16.0 > (0.75 - (y - 2) * 0.3):
                continue
            ch = out.get(x, y)
            if ch in (".", "0"):
                continue
            out.set(x, y, shift(ch, -amount))
    return out


FACE_STYLES = "rao"           # brick ("b") keeps the original rows 2-3
FLOOR_ROWS = {"c": 15, "t": 16, "v": 17, "w": 18, "g": 19}


def build_tileset():
    """Returns (atlas Canvas, tile_map dict)."""
    import architecture as arch
    atlas = Canvas(16 * T, 32 * T)
    tmap = {"tile_size": T, "floor": [], "floor_cracked": [], "floor_moss": [],
            "floor_shadow": {}, "face": {}, "wall_top": {}, "decor": {}, "rug": {},
            "face_styles": {}, "floors": {}, "stairs": {}, "dais": [], "dais_shadow": [],
            "bridge": {}, "riser": {}, "balustrade": {}, "water": {}, "inlay": {},
            "detail": {}, "arch": {}, "water_frames": 4}

    def put(tile, col, row):
        atlas.blit(tile, col * T, row * T)
        return [col, row]

    for v in range(10):
        if v < 6:
            t = floor_tile(v, 100 + v)
            key = "floor"
        elif v < 8:
            t = cracked(floor_tile(0, 200 + v), 300 + v)
            key = "floor_cracked"
        else:
            t = mossy(floor_tile(v - 8, 400 + v), 500 + v)
            key = "floor_moss"
        tmap[key].append(put(t, v, 0))
        tmap["floor_shadow"][f"{v}"] = put(with_top_shadow(t), v, 1)
    # floor_shadow is keyed by the source floor's column
    for course, row in ((0, 2), (1, 3)):
        for variant in range(4):
            for edge in range(4):
                t = face_tile(course, edge, variant, 600 + course * 50 + variant * 7 + edge)
                tmap["face"][f"{course}_{variant}_{edge}"] = put(t, variant * 4 + edge, row)
    canon = sorted(set(canonical_mask(m) for m in range(256)))
    assert len(canon) == 47, len(canon)
    slot = {}
    for i, m in enumerate(canon):
        slot[m] = put(wall_top(m), i % 16, 4 + i // 16)
    for m in range(256):
        tmap["wall_top"][str(m)] = slot[canonical_mask(m)]
    for i, (name, t) in enumerate(decor_tiles().items()):
        tmap["decor"][name] = put(t, i, 7)
    for i, (name, t) in enumerate(rug_tiles().items()):
        tmap["rug"][name] = put(t, i, 8)

    # ---- redesign additions -------------------------------------------
    tmap["face_styles"]["b"] = tmap["face"]
    for si, style in enumerate(FACE_STYLES):
        faces = {}
        for course in (0, 1):
            for variant in range(4):
                for edge in range(4):
                    t = arch.face_tile_style(style, course, edge, variant,
                                             900 + si * 100 + course * 50 + variant * 7 + edge)
                    faces[f"{course}_{variant}_{edge}"] = put(t, variant * 4 + edge, 9 + si * 2 + course)
        tmap["face_styles"][style] = faces
    makers = {"c": arch.cobble_tile, "t": arch.temple_tile, "v": arch.marble_tile,
              "w": arch.worn_tile, "g": arch.earth_tile}
    for mat, row in FLOOR_ROWS.items():
        plain, shadow = [], []
        for v in range(6):
            t = makers[mat](v, 1000 + row * 20 + v)
            plain.append(put(t, v, row))
            shadow.append(put(top_shadow(t), 8 + v, row))
        tmap["floors"][mat] = {"plain": plain, "shadow": shadow}
    for key in range(4):
        tmap["stairs"][str(key)] = put(arch.stairs_tile(bool(key & 1), bool(key & 2)), key, 20)
        d = arch.dais_tile(key)
        tmap["dais"].append(put(d, 4 + key, 20))
        tmap["dais_shadow"].append(put(top_shadow(d), 8 + key, 20))
        tmap["bridge"][str(key)] = put(arch.bridge_tile(bool(key & 1), bool(key & 2)), 12 + key, 20)
        tmap["riser"][str(key)] = put(arch.riser_tile(key), key, 21)
    for m in range(16):
        tmap["balustrade"][str(m)] = put(arch.balustrade_tile(m), m, 22)
        base = None
        for f in range(4):
            cell = put(arch.water_tile(m, f), (m % 4) * 4 + f, 23 + m // 4)
            base = base or cell
        tmap["water"][str(m)] = base
        tmap["inlay"][str(m)] = put(arch.inlay_tile(m), m, 27)
    for i, (name, d) in enumerate(arch.details().items()):
        upper, lower = Canvas(T, T), Canvas(T, T)
        for y in range(T):
            for x in range(T):
                upper.set(x, y, d.get(x, y))
                lower.set(x, y, d.get(x, y + T))
        tmap["detail"][name] = [put(upper, i, 28), put(lower, i, 29)]
    face_fns = {"b": lambda course: face_tile(course, 0, 0, 600 + course * 50)}
    for si, style in enumerate(FACE_STYLES):
        face_fns[style] = (lambda st, k: lambda course: arch.face_tile_style(
            st, course, 0, 0, 900 + k * 100 + course * 50))(style, si)
    for si, style in enumerate("b" + FACE_STYLES):
        left, right = arch.arch_tiles(face_fns[style])
        tmap["arch"][style] = [put(left, si * 2, 30), put(right, si * 2 + 1, 30)]
    for i, (name, t) in enumerate(arch.decor_tiles_extra().items()):
        tmap["decor"][name] = put(t, i, 31)
    return atlas, tmap


# ------------------------------------------------------------------- props
def torch_frames():
    """Wall torch, 16x16, 6 frames. Anchor: centre of the tile it hangs on."""
    flames = [
        ["..T..", ".TUT.", ".SUS.", "RSTSR", ".RSR."],
        [".T...", ".TT..", "STUT.", "RSUSR", ".RSR."],
        ["...T.", "..TT.", ".TUTS", "RSUSR", ".RSR."],
        ["..T..", ".TUT.", "STUTS", "RSUSR", ".RRR."],
        ["..U..", ".TUT.", ".SUS.", "RSTSR", ".RSR."],
        [".....", "..T..", ".TUT.", "RSUSR", ".RSR."],
    ]
    frames = []
    for f in flames:
        c = Canvas(16, 16)
        c.rect(7, 8, 2, 5, "M"); c.set(7, 8, "N"); c.set(7, 9, "N")     # handle
        c.rect(6, 12, 4, 1, "B"); c.rect(7, 13, 2, 2, "A")              # bracket
        c.set(6, 13, "B"); c.set(9, 13, "B")
        for y, row in enumerate(f):
            for x, ch in enumerate(row):
                if ch != ".":
                    c.set(5 + x, 3 + y, ch)
        frames.append(c.outlined())
    return frames


def brazier_frames():
    """Standing iron brazier, 16x32 frames, 4 frames. Anchor (8, 29)."""
    frames = []
    for i in range(4):
        c = Canvas(16, 32)
        c.line(4, 28, 6, 22, "B"); c.line(11, 28, 9, 22, "A")          # legs
        c.line(5, 28, 7, 22, "C")
        c.rect(3, 18, 10, 4, "B"); c.hline(3, 12, 18, "D"); c.hline(4, 11, 21, "A")
        c.hline(2, 13, 17, "C")
        for x in range(4, 12):                                          # embers
            c.set(x, 17, "R" if (x + i) % 3 else "S")
        heights = [[3, 6, 8, 7, 5, 3], [4, 7, 7, 8, 4, 2], [2, 5, 9, 6, 6, 3], [3, 7, 8, 8, 5, 2]][i]
        for k, h in enumerate(heights):
            x = 5 + k
            for y in range(h):
                yy = 16 - y
                ch = "U" if y < h * 0.35 and 1 <= k <= 4 else ("T" if y < h * 0.65 else "S")
                if y == h - 1:
                    ch = "R" if k in (0, 5) else "S"
                c.set(x, yy, ch)
        c.set(6 + (i % 3), 16 - heights[2] - 2, "T")                   # spark
        frames.append(c.outlined())
    return frames


def barrel():
    c = Canvas(16, 16)
    c.shaded_ellipse(8, 9, 5.5, 6.0, ["L", "M", "N", "P"], light=(-0.7, -0.4))
    c.rect(3, 4, 10, 1, "K")
    c.ellipse(8, 4.5, 4.5, 1.6, "M"); c.hline(5, 10, 4, "N")
    c.hline(3, 12, 7, "B"); c.hline(3, 12, 12, "B")
    c.set(4, 7, "D"); c.set(4, 12, "D")
    return c.outlined()


def crate():
    c = Canvas(16, 16)
    c.rect(2, 3, 12, 11, "M")
    c.rect(2, 3, 12, 2, "N"); c.hline(2, 13, 3, "P")
    for y in (7, 10):
        c.hline(3, 12, y, "L")
    c.line(3, 13, 12, 5, "N"); c.line(3, 12, 11, 5, "L")
    c.vline(2, 3, 13, "N"); c.vline(13, 3, 13, "L")
    c.hline(2, 13, 13, "K")
    return c.outlined()


def urn(broken=False):
    c = Canvas(16, 16)
    if not broken:
        c.shaded_ellipse(8, 10, 5, 4.5, ["f", "g", "h"], light=(-0.7, -0.5))
        c.rect(6, 3, 4, 3, "g"); c.hline(5, 10, 3, "h"); c.hline(6, 9, 2, "f")
        c.hline(4, 11, 10, "H"); c.hline(5, 10, 11, "G")
        c.set(5, 8, "h")
    else:
        c.shaded_ellipse(5, 13, 2.5, 1.5, ["f", "g", "h"])
        c.shaded_ellipse(11, 13, 2.0, 1.2, ["f", "g"])
        c.set(8, 12, "g"); c.set(9, 14, "H"); c.set(3, 11, "f")
    return c.outlined()


def statue():
    """Knight statue on a plinth, 16x32. Anchor (8, 30)."""
    from knight import DOWN
    body = DOWN.mapped(lambda ch: {"A": "3", "B": "4", "C": "5", "D": "6", "E": "7",
                                     "F": "3", "G": "4", "H": "5", "I": "6", "J": "7",
                                     "K": "3", "L": "4", "M": "5", "N": "6", "P": "7",
                                     "Q": "4", "R": "5", "S": "6", "T": "7", "U": "8",
                                     "1": "2"}.get(ch, ch))
    c = Canvas(16, 32)
    c.blit(body, 0, 0)
    c.rect(2, 23, 12, 7, "4")
    c.hline(2, 13, 23, "6"); c.hline(2, 13, 24, "5")
    c.vline(2, 23, 29, "5"); c.vline(13, 23, 29, "3"); c.hline(2, 13, 29, "3")
    return c.outlined()


def banner():
    """Crimson heraldic banner hanging over two wall-face tiles (16x32)."""
    c = Canvas(16, 32)
    c.hline(1, 14, 2, "M"); c.set(1, 2, "P"); c.set(14, 2, "L")
    c.rect(3, 3, 10, 22, "H")
    c.vline(3, 3, 24, "I"); c.vline(12, 3, 24, "G")
    for x in range(3, 13):                       # swallow-tail bottom
        drop = abs(x - 7.5)
        for y in range(25, 25 + int(4 - drop * 0.7)):
            c.set(x, y, "H" if x < 12 else "G")
    c.hline(3, 12, 5, "S"); c.hline(3, 12, 21, "S")
    # gold emblem: a sword over a shield
    c.vline(7, 8, 18, "T"); c.vline(8, 8, 18, "S")
    c.hline(5, 10, 11, "T")
    c.ellipse(7.5, 15, 3, 3, "R"); c.vline(7, 13, 17, "T"); c.vline(8, 13, 17, "S")
    return c.outlined()


def sign():
    c = Canvas(16, 16)
    c.rect(7, 9, 2, 6, "M"); c.set(7, 9, "N")
    c.rect(2, 2, 12, 8, "N")
    c.hline(2, 13, 2, "P"); c.hline(2, 13, 9, "L"); c.vline(13, 2, 9, "L")
    for y in (4, 6):
        c.hline(4, 11, y, "L")
    c.hline(4, 8, 8, "L")
    return c.outlined()


def light_texture(size, bands=6):
    """Banded radial light mask (white, alpha falls off in hard steps)."""
    from PIL import Image
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    half = size / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - half, y + 0.5 - half) / half
            if d >= 1.0:
                continue
            f = (1.0 - d) * bands + (BAYER4[y % 4][x % 4] / 16.0 - 0.5) * 0.5
            band = max(0, min(bands, math.ceil(f)))
            a = int(255 * (band / bands) ** 1.4)
            px[x, y] = (255, 255, 255, a)
    return img
