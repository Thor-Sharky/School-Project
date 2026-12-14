"""Architecture added for the dungeon redesign: masonry styles, floor
finishes, water, stairs, raised platforms, balustrades, wall carvings,
arches, extra floor decor and the new props (columns, racks, altars...).

Same rules as environment.py: master palette only, 16x16 grid, light from
the top-left, 1px dark outline around props, ordered (Bayer) dithering
only, no anti-aliasing. Every tile that repeats is drawn so it wraps
seamlessly at its edges.
"""
import math

from canvas import Canvas, BAYER4, rng

T = 16
N, E, S, W = 1, 2, 4, 8

# ------------------------------------------------------------ wall masonry
# Each style has a fixed block layout per course (so every variant tiles with
# every other) and the variants only change the surface: 0 plain, 1 worn,
# 2 cracked, 3 mossy / rooted.


def _lip_and_base(c, course):
    if course == 0:
        c.hline(0, 15, 0, "6")
        c.hline(0, 15, 1, "4")
    else:
        c.hline(0, 15, 14, "2")
        c.hline(0, 15, 15, "1")


def _edges(c, edge):
    if edge & 1:
        c.vline(0, 0, 15, "5")
        c.vline(1, 0, 15, "3")
    if edge & 2:
        c.vline(15, 0, 15, "1")
        c.vline(14, 0, 15, "2")


def _stone(c, x0, y0, w, h, fill, hi, lo, wrap=True, round_corners=False):
    """A block from (x0, y0), w x h, wrapping horizontally inside the tile."""
    for yy in range(y0, y0 + h):
        for k in range(w):
            x = (x0 + k) % T if wrap else x0 + k
            ch = fill
            if yy == y0:
                ch = hi
            elif yy == y0 + h - 1 or k == w - 1:
                ch = lo
            elif k == 0:
                ch = hi
            if round_corners and (k in (0, w - 1)) and yy in (y0, y0 + h - 1):
                continue
            c.set(x, yy, ch)


ROUGH_ROWS = {  # course -> [(y0, h, [stone start x...])], wrapping at 16
    0: [(1, 7, [2, 9]), (8, 8, [5, 13])],
    1: [(0, 7, [0, 7, 11]), (7, 7, [3, 10])],
}


def rough_face(course, edge, variant, seed):
    """Prison masonry: big, roughly squared stones of uneven size with deep
    dark joints. Lighter than the cobbled floor so walls never blend into it."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "1")
    for ri, (y0, h, starts) in enumerate(ROUGH_ROWS[course]):
        for si, sx in enumerate(starts):
            nx = starts[(si + 1) % len(starts)]
            w = (nx - sx) % T or T
            tone = (ri * 2 + si + course) % 3
            fill, hi, lo = (("4", "5", "3"), ("4", "5", "2"), ("3", "4", "2"))[tone]
            for yy in range(y0, y0 + h - 1):
                for k in range(w - 1):
                    x = (sx + k) % T
                    corner = k in (0, w - 2) and yy in (y0, y0 + h - 2)
                    if corner:
                        continue
                    ch = fill
                    if yy == y0 or k == 0:
                        ch = hi
                    elif yy == y0 + h - 2 or k == w - 2:
                        ch = lo
                    c.set(x, yy, ch)
            for _ in range(2):                  # tool marks / pits
                x, yy = (sx + r.randint(2, max(2, w - 3))) % T, r.randint(y0 + 2, y0 + h - 3)
                c.set(x, yy, lo)
    if course == 0:
        c.hline(0, 15, 0, "5")
    else:
        c.hline(0, 15, 14, "2")
        c.hline(0, 15, 15, "1")
    _surface(c, course, variant, r, moss=("W", "X", "V"))
    _edges(c, edge)
    return c


def ashlar_face(course, edge, variant, seed, ancient=False):
    """Temple masonry: big dressed blocks; a dentil cornice under the cap and
    a moulded plinth where the wall meets the floor. `ancient` erodes it."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "2")
    if course == 0:
        c.hline(0, 15, 0, "6")
        c.hline(0, 15, 1, "5")
        c.hline(0, 15, 2, "3")
        for x in range(T):                     # dentils
            c.set(x, 3, "5" if x % 4 in (0, 1) else "2")
            c.set(x, 4, "4" if x % 4 in (0, 1) else "1")
        c.hline(0, 15, 5, "2")
        _stone(c, 0, 6, 16, 10, "4", "5", "3", round_corners=ancient)
        c.vline(15, 6, 15, "2")                # joint at the tile edge
        c.vline(14, 7, 14, "3")
    else:
        _stone(c, 8, 0, 16, 10, "4", "5", "3", round_corners=ancient)
        c.vline(7, 0, 9, "2")
        c.vline(6, 1, 8, "3")
        c.hline(0, 15, 10, "2")                # plinth
        c.hline(0, 15, 11, "5")
        c.hline(0, 15, 12, "4")
        c.hline(0, 15, 13, "4")
        c.hline(0, 15, 14, "2")
        c.hline(0, 15, 15, "1")
    if ancient:
        for _ in range(9):                     # erosion pits and chips
            x, y = r.randint(0, 15), r.randint(6 if course == 0 else 0, 13 if course else 15)
            if c.get(x, y) == "4":
                c.set(x, y, r.choice(["3", "3", "5"]))
        if course == 0:                        # broken dentils
            for x in r.sample(range(T), 3):
                c.set(x, 3, "2"); c.set(x, 4, "2")
    _surface(c, course, variant, r, moss=("W", "X", "V") if not ancient else ("X", "Y", "W"),
             heavy=ancient)
    _edges(c, edge)
    return c


def _surface(c, course, variant, r, moss, heavy=False):
    if variant == 1:                           # worn: lighter scuffs, a chip
        for _ in range(5):
            x, y = r.randint(1, 14), r.randint(3, 13)
            if c.get(x, y) in ("4", "3"):
                c.set(x, y, "5" if r.random() < 0.5 else "3")
    if variant == 2:                           # cracked
        x = r.randint(4, 11)
        for y in range(2 if course == 0 else 0, 14 if course else 16):
            c.set(x, y, "1")
            if r.random() < 0.3:
                c.set(x + 1, y, "2")
            x += r.choice([-1, 0, 0, 1])
    if variant == 3:                           # moss creeping down / up
        count = 18 if heavy else 11
        for _ in range(count):
            x = r.randint(0, 15)
            y = r.randint(7, 15) if course == 1 else r.randint(2, 9)
            c.set(x, y, r.choice(moss))
        if heavy:
            x = r.randint(3, 12)               # a hanging root
            for y in range(0, r.randint(6, 13)):
                c.set(x, y, "L" if y % 3 else "M")
                if r.random() < 0.3:
                    x += r.choice([-1, 1])


def face_tile_style(style, course, edge, variant, seed):
    if style == "r":
        return rough_face(course, edge, variant, seed)
    if style == "a":
        return ashlar_face(course, edge, variant, seed)
    if style == "o":
        return ashlar_face(course, edge, variant, seed, ancient=True)
    raise ValueError(style)


# ------------------------------------------------------------------ floors
def _wrap_set(c, x, y, ch):
    c.set(x % T, y % T, ch)


COBBLE_CENTRES = None


def _cobble_centres():
    global COBBLE_CENTRES
    if COBBLE_CENTRES is None:
        r = rng(4242)
        pts = []
        for row in range(4):
            for col in range(4):
                ox = 2 if row % 2 else 0
                pts.append((col * 4 + ox + r.choice([0, 0, 1]) + 1.5,
                            row * 4 + r.choice([0, 1]) + 1.5,
                            r.choice([1.7, 1.9, 2.1])))
        COBBLE_CENTRES = pts
    return COBBLE_CENTRES


def cobble_tile(variant, seed):
    """Prison floor: small rounded setts in dark mortar."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "1")
    for i, (cx, cy, rad) in enumerate(_cobble_centres()):
        light = r.random()
        ramp = ["2", "3", "4"] if light < 0.75 else ["3", "4", "5"]
        for y in range(int(cy - rad) - 1, int(cy + rad) + 2):
            for x in range(int(cx - rad) - 1, int(cx + rad) + 2):
                nx, ny = (x + 0.5 - cx) / rad, (y + 0.5 - cy) / (rad * 0.85)
                d = nx * nx + ny * ny
                if d > 1.0:
                    continue
                lum = -0.6 * nx - 0.7 * ny + 0.4
                k = 2 if lum > 0.55 else (1 if lum > -0.2 else 0)
                _wrap_set(c, x, y, ramp[k])
    if variant >= 4:                           # grime / a missing sett
        x, y = r.randint(2, 13), r.randint(2, 13)
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            c.set(x + dx, y + dy, "1")
    if variant == 5:
        for _ in range(5):
            c.set(r.randint(0, 15), r.randint(0, 15), "L")
    return c


def temple_tile(variant, seed):
    """Temple floor: long slabs laid in running bond with fine joints."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "3")
    for row, off in ((0, 0), (1, 8)):
        y0 = row * 8
        c.hline(0, 15, y0 + 7, "2")
        jx = (off + 15) % T
        c.vline(jx, y0, y0 + 7, "2")
        for x in range(T):
            if x != jx:
                c.set(x, y0, "4")
        sx = (jx + 1) % T
        c.vline(sx, y0, y0 + 6, "4")
    for _ in range(4):
        x, y = r.randint(1, 14), r.randint(1, 14)
        if c.get(x, y) == "3":
            c.set(x, y, r.choice(["4", "2"]))
    if variant == 3:                           # polished glint
        c.set(4, 3, "5"); c.set(5, 3, "5"); c.set(12, 11, "5")
    if variant == 4:                           # engraved line along a slab
        c.hline(2, 12, 4, "2"); c.hline(3, 13, 5, "4")
    if variant == 5:                           # worn hollow
        for (x, y) in ((6, 10), (7, 10), (8, 11), (7, 12), (6, 11), (9, 12)):
            c.set(x, y, "2")
    return c


def marble_tile(variant, seed):
    """Vault floor: polished checker of pale and dark marble with veins."""
    r = rng(seed)
    c = Canvas(T, T)
    for y in range(T):
        for x in range(T):
            light = ((x // 8) + (y // 8)) % 2 == 0
            c.set(x, y, "4" if light else "2")
    for q in range(4):                         # bevel each square
        qx, qy = (q % 2) * 8, (q // 2) * 8
        light = (q % 2 + q // 2) % 2 == 0
        c.hline(qx, qx + 7, qy, "5" if light else "3")
        c.vline(qx, qy, qy + 7, "5" if light else "3")
        c.hline(qx, qx + 7, qy + 7, "3" if light else "1")
        c.vline(qx + 7, qy, qy + 7, "3" if light else "1")
        x, y = qx + r.randint(1, 3), qy + r.randint(1, 3)   # a vein
        for _ in range(r.randint(3, 6)):
            if qx < x < qx + 7 and qy < y < qy + 7:
                c.set(x, y, "6" if light else "3")
            x += 1
            y += r.choice([0, 1])
    if variant >= 3:
        c.set(r.randint(9, 14), r.randint(1, 6), "6")
    return c


def worn_tile(variant, seed):
    """Gate of Dawn floor: ancient flagstones with rounded, eroded edges,
    earth and grass pushing up through the joints."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "L")
    splits = [(0, 0, 16, 16)] if variant in (0, 3) else (
        [(0, 0, 16, 9), (0, 9, 16, 7)] if variant in (1, 4) else
        [(0, 0, 9, 16), (9, 0, 7, 16)])
    for (x, y, w, h) in splits:
        for yy in range(y, y + h - 1):
            for xx in range(x, x + w - 1):
                corner = (xx in (x, x + w - 2)) and (yy in (y, y + h - 2))
                if corner:
                    continue
                ch = "3"
                if yy == y or xx == x:
                    ch = "4"
                elif yy == y + h - 2 or xx == x + w - 2:
                    ch = "2"
                c.set(xx, yy, ch)
    for _ in range(10):                        # erosion
        x, y = r.randint(1, 14), r.randint(1, 14)
        if c.get(x, y) == "3":
            c.set(x, y, r.choice(["2", "2", "4"]))
    if variant >= 3:                           # grass in the joints
        for _ in range(4):
            x, y = r.randint(0, 15), r.randint(0, 15)
            if c.get(x, y) == "L":
                c.set(x, y, "X")
                c.set(x, y - 1, "W")
    return c


def earth_tile(variant, seed):
    """Earth and grass where daylight and roots reach in."""
    r = rng(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "L")
    for y in range(T):
        for x in range(T):
            v = BAYER4[y % 4][(x + variant) % 4]
            n = (x * 7 + y * 11 + variant * 5) % 13
            if n < 3:
                c.set(x, y, "M")
            elif n == 7 and v > 8:
                c.set(x, y, "K")
    for _ in range(4 + variant % 3):           # grass tufts
        x, y = r.randint(1, 14), r.randint(3, 14)
        c.set(x, y, "X"); c.set(x - 1, y, "W"); c.set(x + 1, y, "W")
        c.set(x, y - 1, "Y")
        if r.random() < 0.5:
            c.set(x + 1, y - 1, "X")
    for _ in range(2):                         # pebbles
        x, y = r.randint(1, 14), r.randint(1, 14)
        c.set(x, y, "4"); c.set(x + 1, y, "3")
    return c


def stairs_tile(left_open, right_open):
    """Two steps per tile, climbing north. Open sides get a stone cheek."""
    c = Canvas(T, T)
    for s in range(2):
        y = s * 8
        c.hline(0, 15, y, "6")                 # nosing
        c.hline(0, 15, y + 1, "5")
        c.rect(0, y + 2, T, 2, "4")            # tread
        c.hline(0, 15, y + 4, "3")             # riser (faces the viewer)
        c.hline(0, 15, y + 5, "3")
        c.hline(0, 15, y + 6, "2")
        c.hline(0, 15, y + 7, "1")             # shadow of the next step
        for x in (3, 9, 13):                   # wear on the tread
            c.set(x + s * 2, y + 2, "5")
    if left_open:
        c.rect(0, 0, 3, T, "4")
        c.vline(0, 0, 15, "5")
        c.vline(2, 0, 15, "2")
        for y in (0, 8):
            c.set(1, y, "6")
    if right_open:
        c.rect(13, 0, 3, T, "3")
        c.vline(15, 0, 15, "1")
        c.vline(13, 0, 15, "4")
        for y in (0, 8):
            c.set(14, y, "5")
    return c


def dais_tile(variant):
    """Top of a raised platform: large polished slabs, lighter than the floor."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "4")
    c.hline(0, 15, 0, "5")
    c.vline(0, 0, 15, "5")
    c.hline(0, 15, 15, "3")
    c.vline(15, 0, 15, "3")
    if variant == 1:
        c.set(4, 4, "6"); c.set(5, 4, "6"); c.set(11, 10, "5")
    if variant == 2:
        c.set(8, 7, "3"); c.set(9, 8, "3"); c.set(10, 8, "3")
    if variant == 3:
        c.hline(3, 12, 7, "3"); c.hline(3, 12, 8, "5")
    return c


def bridge_tile(water_w, water_e):
    """Stone bridge deck over the channel; a kerb where water lies alongside."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "4")
    for y in (0, 8):                           # cross-laid slabs
        c.hline(0, 15, y, "5")
        c.hline(0, 15, y + 7, "2")
    c.set(7, 3, "3"); c.set(11, 12, "3"); c.set(3, 10, "5")
    if water_w:
        c.rect(0, 0, 3, T, "5")
        c.vline(0, 0, 15, "6")
        c.vline(2, 0, 15, "3")
        for y in (3, 11):
            c.set(1, y, "3")
    if water_e:
        c.rect(13, 0, 3, T, "4")
        c.vline(15, 0, 15, "2")
        c.vline(13, 0, 15, "5")
        for y in (3, 11):
            c.set(14, y, "2")
    return c


def riser_tile(edge):
    """Front face of a raised dais (solid): a lip, a carved band, a shadow."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "4")
    c.hline(0, 15, 0, "6")
    c.hline(0, 15, 1, "5")
    c.hline(0, 15, 2, "3")
    c.rect(0, 3, T, 9, "4")
    c.hline(0, 15, 6, "3")                     # carved band
    c.hline(0, 15, 7, "5")
    for x in range(0, T, 4):
        c.set(x + 1, 9, "3"); c.set(x + 2, 9, "3")
    c.hline(0, 15, 12, "3")
    c.hline(0, 15, 13, "2")
    c.hline(0, 15, 14, "1")
    c.hline(0, 15, 15, "1")
    _edges(c, edge)
    return c


def balustrade_tile(mask):
    """Stone balustrade (solid). mask: neighbouring balustrade/riser cells."""
    c = Canvas(T, T)
    horiz = bool(mask & (E | W)) or not (mask & (N | S))
    vert = bool(mask & (N | S))
    if vert:                                    # rail seen from above
        c.rect(5, 0, 6, T, "4")
        c.vline(5, 0, 15, "5")
        c.vline(6, 0, 15, "5")
        c.vline(10, 0, 15, "3")
        c.vline(11, 0, 15, "1")
        c.vline(12, 0, 15, "1")                 # its shadow on the floor
        for y in (3, 11):                       # balusters peeking out
            c.set(4, y, "0"); c.set(4, y + 1, "0")
        if not mask & N:
            c.rect(4, 0, 8, 4, "5"); c.hline(4, 11, 0, "6"); c.vline(11, 0, 3, "3")
        if not mask & S:
            c.rect(4, 11, 8, 5, "4"); c.hline(4, 11, 11, "6"); c.vline(11, 11, 15, "2")
            c.hline(4, 11, 15, "1")
    if horiz and not vert:                      # balusters seen from the front
        c.hline(0, 15, 3, "6")                  # hand rail
        c.hline(0, 15, 4, "5")
        c.hline(0, 15, 5, "3")
        for x in (1, 5, 9, 13):
            c.vline(x, 6, 12, "5")
            c.vline(x + 1, 6, 12, "4")
            c.vline(x + 2, 7, 12, "3")
            c.set(x + 1, 9, "6")                # swelling of the baluster
        c.hline(0, 15, 13, "4")                 # base
        c.hline(0, 15, 14, "2")
        c.hline(0, 15, 15, "1")
        c.hline(0, 15, 2, "0")
        if not mask & W:
            c.rect(0, 1, 3, 15, "4"); c.vline(0, 1, 15, "5"); c.hline(0, 2, 1, "6")
        if not mask & E:
            c.rect(13, 1, 3, 15, "3"); c.vline(15, 1, 15, "2"); c.hline(13, 15, 1, "5")
    return c


def water_tile(mask, frame):
    """Channel water. mask bits = sides that are NOT water (a stone edge)."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "n")
    for y in range(T):                          # depth dither towards the bottom
        for x in range(T):
            if BAYER4[y % 4][x % 4] < (y % 8) // 3:
                c.set(x, y, "m")
    waves = [(1, 3), (9, 6), (4, 10), (12, 13), (6, 15)]
    for i, (wx, wy) in enumerate(waves):
        x0 = wx + frame * (1 if i % 2 == 0 else -1)
        for k in range(4 if i % 2 else 3):
            _wrap_set(c, x0 + k, wy, "o")
        if (frame + i) % 4 == 0:
            _wrap_set(c, x0 + 1, wy - 1, "p")
    if mask & N:                                # the bank's wall drops into the water
        c.rect(0, 0, T, 4, "3")
        c.hline(0, 15, 0, "5")
        c.hline(0, 15, 3, "2")
        for x in range(0, T, 5):
            c.set(x, 1, "2"); c.set(x, 2, "2")
        c.hline(0, 15, 4, "m")
        c.hline(0, 15, 5, "m")
    if mask & S:                                # near bank: a lit kerb
        c.hline(0, 15, 13, "m")
        c.hline(0, 15, 14, "5")
        c.hline(0, 15, 15, "4")
    if mask & W:
        c.vline(0, 0, 15, "4")
        c.vline(1, 0, 15, "m")
    if mask & E:
        c.vline(15, 0, 15, "2")
        c.vline(14, 0, 15, "m")
    if mask & N and mask & W:
        c.rect(0, 0, 2, 4, "3")
    if mask & N and mask & E:
        c.rect(14, 0, 2, 4, "2")
    return c


def inlay_tile(mask):
    """Stone mosaic with a gilded border on every side that has no inlay
    neighbour (mask bits = sides WITHOUT inlay)."""
    c = Canvas(T, T)
    c.rect(0, 0, T, T, "2")
    for y in range(T):
        for x in range(T):
            d = abs((x % 8) - 3.5) + abs((y % 8) - 3.5)
            if d < 1.0:
                c.set(x, y, "R")
            elif d < 2.0:
                c.set(x, y, "5")
            elif d < 3:
                c.set(x, y, "4")
            elif (x + y) % 2 == 0 and d > 5.5:
                c.set(x, y, "3")
    if mask & N:
        c.hline(0, 15, 0, "1"); c.hline(0, 15, 1, "R"); c.hline(0, 15, 2, "3")
    if mask & S:
        c.hline(0, 15, 15, "1"); c.hline(0, 15, 14, "Q"); c.hline(0, 15, 13, "R")
    if mask & W:
        c.vline(0, 0, 15, "1"); c.vline(1, 0, 15, "R"); c.vline(2, 0, 15, "3")
    if mask & E:
        c.vline(15, 0, 15, "1"); c.vline(14, 0, 15, "Q"); c.vline(13, 0, 15, "R")
    for (bit_a, bit_b, x, y) in ((N, W, 1, 1), (N, E, 14, 1), (S, W, 1, 14), (S, E, 14, 14)):
        if mask & bit_a and mask & bit_b:
            c.set(x, y, "S")
    return c


# ------------------------------------------------------ wall-face details
# 16x32 overlays (upper half on the upper face row, lower half on the lower
# one). Transparent wherever the wall shows through.

def _niche(c, inner):
    """Round-headed niche from y=5 to y=28, x 3..12."""
    for y in range(5, 29):
        for x in range(3, 13):
            if y < 9:
                dx = abs(x - 7.5)
                if dx > 1.5 + (y - 5) * 1.3:
                    continue
            c.set(x, y, inner)
    for y in range(5, 29):                      # frame: lit left, dark right
        for x in range(2, 14):
            if c.get(x, y) != ".":
                continue
            nb = [c.get(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            if inner in nb:
                c.set(x, y, "6" if x < 8 else "3")
    c.hline(3, 12, 28, "5")                     # sill
    c.hline(2, 13, 29, "6")
    c.hline(2, 13, 30, "3")


def detail_niche_skulls():
    c = Canvas(16, 32)
    _niche(c, "1")
    c.rect(4, 22, 8, 6, "0")
    for (sx, sy) in ((5.5, 24.5), (10, 25)):    # two skulls
        c.ellipse(sx, sy, 2.2, 2.0, "d")
        c.set(int(sx) - 1, int(sy), "0"); c.set(int(sx) + 1, int(sy), "0")
        c.set(int(sx) - 1, int(sy) - 2, "e")
        c.set(int(sx), int(sy) + 2, "c")
    c.ellipse(8, 19, 2.3, 2.1, "d")             # one stacked on top
    c.set(7, 19, "0"); c.set(9, 19, "0"); c.set(7, 17, "e"); c.set(8, 21, "c")
    c.line(4, 27, 11, 27, "c")                  # a long bone at the bottom
    c.set(3, 27, "e"); c.set(12, 27, "e")
    return c


def detail_niche_candle():
    c = Canvas(16, 32)
    _niche(c, "1")
    for y in range(10, 27):                     # warm glow on the back wall
        for x in range(4, 12):
            d = math.hypot(x - 7.5, (y - 18) * 0.7)
            if d < 3.2 and BAYER4[y % 4][x % 4] > 4:
                c.set(x, y, "Q")
            elif d < 5 and BAYER4[y % 4][x % 4] > 11:
                c.set(x, y, "Q")
    c.rect(6, 21, 3, 6, "e"); c.vline(8, 21, 26, "d")
    c.rect(9, 23, 2, 4, "d"); c.set(9, 23, "e")
    c.set(7, 20, "0")
    c.set(7, 19, "S"); c.set(7, 18, "T"); c.set(7, 17, "U"); c.set(8, 18, "S")
    c.set(10, 22, "T"); c.set(10, 21, "U")
    return c


def detail_niche_urn():
    c = Canvas(16, 32)
    _niche(c, "1")
    c.shaded_ellipse(8, 23.5, 3.5, 3.2, ["f", "g", "h"], light=(-0.7, -0.5))
    c.rect(6, 18, 4, 3, "g"); c.hline(6, 9, 18, "h"); c.hline(5, 10, 17, "g")
    c.hline(5, 10, 23, "H")
    c.hline(4, 11, 27, "0")
    return c


def detail_relief_sun():
    """The temple's motif: a rising sun carved in a framed panel."""
    c = Canvas(16, 32)
    c.rect(2, 5, 12, 23, "4")
    c.hline(2, 13, 5, "6"); c.vline(2, 5, 27, "6")       # raised frame
    c.hline(2, 13, 27, "2"); c.vline(13, 5, 27, "2")
    c.hline(3, 12, 6, "3"); c.vline(3, 6, 26, "3")       # inner groove
    c.rect(4, 7, 9, 19, "3")
    c.hline(4, 12, 21, "5")                              # horizon
    c.hline(4, 12, 22, "2")
    for y in range(15, 21):                              # sun disc
        for x in range(4, 13):
            if math.hypot(x - 8, (y - 21) * 1.0) <= 4.6:
                c.set(x, y, "6" if x < 9 and y < 19 else "5")
    for ang in (-70, -40, -10, 20, 50, 80):              # rays
        a = math.radians(ang - 90)
        for rr in range(6, 10):
            x = int(round(8 + math.cos(a) * rr * 0.62))
            y = int(round(21 + math.sin(a) * rr * 1.25))
            if 4 <= x <= 12 and 7 <= y <= 20:
                c.set(x, y, "5")
    for x in range(4, 13, 2):                            # waves under the horizon
        c.set(x, 24, "4"); c.set(x + 1, 25, "4")
    return c


def detail_pilaster():
    """An engaged column, giving long walls a rhythm."""
    c = Canvas(16, 32)
    shaft = ["6", "5", "5", "4", "4", "4", "3", "2"]
    for y in range(6, 27):
        for i, ch in enumerate(shaft):
            c.set(4 + i, y, ch)
    c.rect(2, 2, 12, 2, "5"); c.hline(2, 13, 2, "6"); c.vline(13, 2, 3, "3")
    c.rect(3, 4, 10, 2, "4"); c.hline(3, 12, 5, "3")
    c.rect(2, 27, 12, 2, "5"); c.hline(2, 13, 27, "6"); c.hline(2, 13, 29, "2")
    c.vline(13, 27, 28, "3")
    for y in range(8, 26, 2):
        c.set(6, y, "6")
    return c


def detail_slit():
    """Arrow slit of the fortified corridor."""
    c = Canvas(16, 32)
    for y in range(7, 27):
        w = 3 if 15 <= y <= 17 else 1
        for x in range(8 - w, 8 + w):
            c.set(x, y, "0")
    for y in range(6, 28):                       # splayed reveal
        c.set(6, y, "5")
        c.set(9, y, "2")
    c.hline(4, 11, 14, "5"); c.hline(4, 11, 18, "2")
    c.rect(5, 15, 6, 3, "0")
    c.hline(5, 10, 27, "6")
    return c


def detail_chains_wall():
    """An iron ring with shackles hanging from it."""
    c = Canvas(16, 32)
    c.rect(6, 7, 4, 3, "B"); c.set(6, 7, "D"); c.set(9, 9, "A")
    c.set(7, 8, "1"); c.set(8, 8, "1")
    for side, x0 in ((-1, 7), (1, 8)):           # two chains
        x = x0
        for y in range(10, 24):
            c.set(x, y, "C" if y % 2 else "A")
            if y % 4 == 0:
                x += side
        c.rect(x - 1, 24, 3, 3, "B")             # shackle
        c.set(x, 25, "0"); c.set(x - 1, 24, "D")
    return c.outlined()


def detail_window_bars():
    """A small barred window high in a cell wall."""
    c = Canvas(16, 32)
    c.rect(3, 6, 10, 9, "0")
    c.rect(4, 7, 8, 7, "i")                      # a glimpse of night sky
    c.set(5, 8, "l"); c.set(10, 11, "k")
    for x in (5, 8, 11):
        c.vline(x, 6, 14, "C"); c.set(x, 6, "D")
    c.hline(2, 13, 5, "5"); c.vline(2, 5, 15, "5"); c.vline(13, 5, 15, "2")
    c.hline(2, 13, 15, "6"); c.hline(2, 13, 16, "3")
    for y in range(17, 26):                      # damp streak below
        if BAYER4[y % 4][1] > 6:
            c.set(7, y, "2")
    return c


def detail_crack_big():
    """A wall split open: a deep crack with a missing chunk of masonry."""
    c = Canvas(16, 32)
    r = rng(77)
    x = 9
    for y in range(0, 32):
        c.set(x, y, "0")
        c.set(x - 1, y, "1")
        if r.random() < 0.4:
            c.set(x + 1, y, "2")
        x += r.choice([-1, 0, 0, 1])
        x = max(3, min(12, x))
    c.rect(4, 15, 7, 6, "1")                     # hole
    c.rect(5, 16, 5, 4, "0")
    c.hline(4, 10, 14, "2"); c.vline(3, 15, 20, "5"); c.hline(4, 10, 21, "6")
    c.set(6, 17, "2")
    return c


def detail_roots():
    """Roots and creepers hanging down over ancient walls."""
    c = Canvas(16, 32)
    r = rng(91)
    for k, x0 in enumerate((3, 7, 11, 13)):
        x = x0
        length = [26, 30, 20, 14][k]
        for y in range(0, length):
            c.set(x, y, "L" if (y + k) % 4 else "M")
            if y % 5 == 2 and r.random() < 0.7:
                c.set(x + r.choice([-1, 1]), y, r.choice(["X", "W"]))
            if r.random() < 0.25:
                x += r.choice([-1, 1])
                x = max(1, min(14, x))
        c.set(x, length, "K")
    for _ in range(8):
        c.set(r.randint(1, 14), r.randint(0, 8), r.choice(["X", "Y", "W"]))
    return c


def detail_spout():
    """A drain spout pouring water down the face."""
    c = Canvas(16, 32)
    c.rect(5, 14, 6, 4, "4")
    c.hline(5, 10, 14, "6"); c.hline(5, 10, 17, "2"); c.vline(10, 14, 17, "3")
    c.rect(6, 17, 4, 2, "1")
    for y in range(18, 32):
        c.set(7, y, "p" if y % 3 == 0 else "o")
        c.set(8, y, "o" if y % 3 else "n")
    c.set(6, 30, "p"); c.set(9, 31, "p"); c.set(5, 31, "o"); c.set(10, 30, "o")
    for y in range(18, 30):                     # wet streak
        if BAYER4[y % 4][2] > 5:
            c.set(9, y, "n")
    return c


def detail_jamb(left):
    """Carved door-frame piece beside an opening (left = west of the gap)."""
    c = Canvas(16, 32)
    x0 = 10 if left else 0
    for y in range(0, 32):
        for i in range(6):
            x = x0 + i
            ch = ["6", "5", "4", "4", "3", "2"][i] if left else ["5", "4", "4", "3", "2", "1"][i]
            c.set(x, y, ch)
    for y in range(4, 30, 6):
        c.hline(x0, x0 + 5, y, "2")
    c.rect(x0 + 1, 8, 4, 4, "3")                # carved roundel
    c.set(x0 + 2, 9, "S"); c.set(x0 + 3, 9, "S"); c.set(x0 + 2, 10, "R"); c.set(x0 + 3, 10, "R")
    return c


DETAILS = {}


def details():
    if not DETAILS:
        DETAILS.update({
            "niche_skulls": detail_niche_skulls(),
            "niche_candle": detail_niche_candle(),
            "niche_urn": detail_niche_urn(),
            "relief_sun": detail_relief_sun(),
            "pilaster": detail_pilaster(),
            "slit": detail_slit(),
            "chains_wall": detail_chains_wall(),
            "window_bars": detail_window_bars(),
            "crack_big": detail_crack_big(),
            "roots": detail_roots(),
            "spout": detail_spout(),
            "jamb_l": detail_jamb(True),
            "jamb_r": detail_jamb(False),
        })
    return DETAILS


# ------------------------------------------------------------------ arches
def arch_tiles(face_fn):
    """Round arch over a 2-wide passage: returns (left, right) tiles for the
    upper face row. Masonry above the arch ring comes from face_fn(), the
    opening below it is transparent."""
    big = Canvas(32, 16)
    left_face = face_fn(0)
    big.blit(left_face, 0, 0)
    big.blit(left_face, 16, 0)
    cx, cy = 16.0, 16.5
    for y in range(16):
        for x in range(32):
            d = math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * 1.15)
            if d < 12.5:
                big.set(x, y, ".")
            elif d < 15.5:
                ring = d - 12.5
                ch = "6" if ring < 1.0 else ("5" if ring < 2.2 else "3")
                if x > cx + 3:
                    ch = {"6": "5", "5": "4", "3": "2"}[ch]
                big.set(x, y, ch)
    for ang in range(15, 180, 30):              # voussoir joints
        a = math.radians(ang)
        for rr in (13, 14, 15):
            x = int(cx - math.cos(a) * rr)
            y = int(cy - math.sin(a) * rr / 1.15)
            big.set(x, y, "2")
    big.rect(14, 0, 4, 4, "6")                  # keystone
    big.vline(17, 0, 3, "3"); big.hline(14, 17, 4, "2")
    big.set(15, 1, "S"); big.set(16, 1, "S"); big.set(15, 2, "R"); big.set(16, 2, "R")
    left, right = Canvas(T, T), Canvas(T, T)
    for y in range(16):
        for x in range(16):
            left.set(x, y, big.get(x, y))
            right.set(x, y, big.get(x + 16, y))
    return left, right


# ------------------------------------------------------------ floor decor
def decor_tiles_extra():
    tiles = {}
    c = Canvas(T, T)   # straw bedding
    r = rng(5)
    for _ in range(26):
        x, y = r.randint(1, 13), r.randint(4, 13)
        c.line(x, y, x + r.choice([1, 2]), y + r.choice([-1, 0, 1]), r.choice(["d", "c", "S", "R"]))
    tiles["straw"] = c
    c = Canvas(T, T)   # bucket
    c.rect(4, 6, 8, 7, "M"); c.vline(4, 6, 12, "N"); c.vline(11, 6, 12, "L")
    c.ellipse(8, 6, 4, 1.5, "L"); c.ellipse(8, 6, 3, 1, "n")
    c.hline(4, 11, 8, "B"); c.hline(4, 11, 11, "B")
    c.line(4, 5, 8, 2, "B"); c.line(8, 2, 11, 5, "B")
    tiles["bucket"] = c.outlined()
    c = Canvas(T, T)   # debris: small stones and grit
    for (x, y, ch) in ((3, 4, "5"), (4, 4, "4"), (10, 6, "4"), (11, 6, "3"), (7, 11, "5"),
                       (8, 11, "4"), (8, 12, "3"), (13, 12, "4"), (2, 12, "3"), (12, 2, "4")):
        c.set(x, y, ch)
    c.set(4, 5, "1"); c.set(8, 13, "1"); c.set(11, 7, "1")
    tiles["debris"] = c
    c = Canvas(T, T)   # grass tufts
    for (x, y) in ((3, 9), (9, 6), (12, 12), (6, 13)):
        c.set(x, y, "X"); c.set(x - 1, y, "W"); c.set(x + 1, y, "W")
        c.set(x, y - 1, "Y"); c.set(x - 1, y - 2, "X"); c.set(x + 1, y - 1, "X")
    tiles["grass"] = c
    c = Canvas(T, T)   # fallen leaves
    for (x, y, ch) in ((3, 4, "S"), (10, 3, "R"), (6, 10, "Q"), (12, 11, "S"), (8, 7, "R")):
        c.set(x, y, ch); c.set(x + 1, y, ch); c.set(x, y + 1, "Q")
    tiles["leaves"] = c
    c = Canvas(T, T)   # old dark stain
    for y in range(T):
        for x in range(T):
            d = math.hypot(x - 8, (y - 9) * 1.4)
            if d < 5.5 and BAYER4[y % 4][x % 4] < 11:
                c.set(x, y, "F" if d < 3 else "1")
    tiles["stain"] = c
    c = Canvas(T, T)   # heap of skulls
    for (sx, sy) in ((5, 11), (11, 11), (8, 7)):
        c.ellipse(sx, sy, 2.5, 2.2, "d")
        c.set(sx - 1, sy, "0"); c.set(sx + 1, sy, "0"); c.set(sx - 1, sy - 2, "e")
        c.set(sx, sy + 2, "c")
    c.line(2, 14, 13, 13, "c"); c.set(1, 14, "e"); c.set(14, 13, "e")
    tiles["skull_pile"] = c.outlined()
    c = Canvas(T, T)   # chain and shackle on the floor
    x, y = 2, 11
    for k in range(9):
        c.set(x, y, "C" if k % 2 else "A")
        x += 1
        y += (-1 if k % 3 == 0 else 0)
    c.rect(11, 6, 3, 3, "B"); c.set(12, 7, "0"); c.set(11, 6, "D")
    tiles["chains"] = c.outlined()
    c = Canvas(T, T)   # candle stubs
    for (x, y, h) in ((4, 9, 4), (9, 11, 3), (12, 8, 5)):
        c.rect(x, y, 2, h, "e"); c.set(x + 1, y + 1, "d")
        c.set(x, y - 1, "T"); c.set(x, y - 2, "U")
    c.ellipse(8, 13.5, 6, 1.5, "d")
    tiles["candles"] = c.outlined()
    c = Canvas(T, T)   # broken pottery
    c.shaded_ellipse(5, 10, 2.5, 1.5, ["f", "g", "h"])
    c.shaded_ellipse(11, 12, 2, 1.2, ["f", "g"])
    c.set(8, 8, "g"); c.set(9, 9, "H"); c.set(12, 9, "f")
    tiles["pottery"] = c.outlined()
    c = Canvas(T, T)   # wooden stool
    c.rect(4, 5, 8, 3, "N"); c.hline(4, 11, 5, "P"); c.hline(4, 11, 7, "L")
    c.vline(5, 8, 12, "M"); c.vline(10, 8, 12, "L"); c.vline(8, 8, 11, "L")
    tiles["stool"] = c.outlined()
    return tiles


# ------------------------------------------------------------------- props
def _cyl_row(width):
    """Shading across a lit cylinder, light from the left."""
    ramp = ["7", "6", "6", "5", "5", "5", "4", "4", "4", "3", "3", "2"]
    return [ramp[min(len(ramp) - 1, int(i * len(ramp) / width))] for i in range(width)]


def column(height=48):
    """Temple column: square plinth, fluted shaft, capital. Anchor (8, height-2)."""
    c = Canvas(16, height)
    base_y = height - 8
    shade = _cyl_row(10)
    for y in range(9, base_y):
        for i, ch in enumerate(shade):
            c.set(3 + i, y, ch)
        for i in (2, 5, 8):                      # flutes
            c.set(3 + i, y, {"7": "6", "6": "5", "5": "4", "4": "3", "3": "2", "2": "1"}[shade[i]])
    c.rect(1, 1, 14, 3, "6"); c.hline(1, 14, 1, "7"); c.hline(1, 14, 3, "4")   # abacus
    c.vline(14, 1, 3, "3")
    for y in range(4, 9):                         # echinus
        w = 12 - (y - 4)
        x0 = 8 - w // 2
        for i, ch in enumerate(_cyl_row(w)):
            c.set(x0 + i, y, ch)
    c.hline(3, 12, 8, "3")
    c.rect(2, base_y, 12, 3, "5"); c.hline(2, 13, base_y, "6"); c.vline(13, base_y, base_y + 2, "3")
    c.rect(1, base_y + 3, 14, 4, "4"); c.hline(1, 14, base_y + 3, "6")
    c.vline(1, base_y + 3, base_y + 6, "5"); c.vline(14, base_y + 3, base_y + 6, "2")
    c.hline(1, 14, base_y + 6, "2")
    return c.outlined()


def column_broken():
    """A column snapped off: jagged top showing the stone's core. 16x32."""
    full = column(48)
    c = Canvas(16, 32)
    for y in range(32):
        for x in range(16):
            c.set(x, y, full.get(x, y + 16))
    top = [14, 12, 13, 11, 12, 14, 15, 13, 12, 14, 13, 15, 16, 14, 13, 15]
    for x in range(16):
        for y in range(0, top[x]):
            c.set(x, y, ".")
    for x in range(3, 13):                        # broken surface
        c.set(x, top[x], "7" if x < 8 else "6")
        c.set(x, top[x] + 1, "6" if x < 8 else "5")
    c = c.outlined()
    for (x, y) in ((1, 29), (14, 28), (13, 30)):  # chips at the foot
        c.set(x, y, "5"); c.set(x, y + 1, "3")
    return c


def fallen_column():
    """Column drums lying on the floor. 32x16, anchor (16, 14)."""
    c = Canvas(32, 16)
    for (x0, x1) in ((1, 13), (15, 28)):
        for x in range(x0, x1 + 1):
            for y in range(4, 13):
                ch = ["6", "6", "5", "5", "5", "4", "4", "3", "2"][y - 4]
                c.set(x, y, ch)
            if (x - x0) % 3 == 1:
                c.set(x, 5, "7"); c.set(x, 11, "3")
    c.ellipse(29.5, 8.5, 2.2, 4.6, "5")           # cut end of the drum
    c.ellipse(29.5, 8.5, 1.2, 3.0, "6")
    c.set(29, 8, "4")
    for (x, y) in ((14, 9), (14, 10), (2, 13), (3, 13)):
        c.set(x, y, "4")
    return c.outlined()


def rubble_heap():
    """A collapsed heap of masonry blocks. 32x24, anchor (16, 22)."""
    c = Canvas(32, 24)
    blocks = [(2, 14, 9, 7), (10, 12, 10, 9), (19, 15, 10, 6), (6, 8, 8, 6), (15, 6, 8, 7),
              (11, 2, 7, 5), (23, 10, 6, 5)]
    for i, (x, y, w, h) in enumerate(blocks):
        c.rect(x, y, w, h, "4" if i % 2 else "3")
        c.hline(x, x + w - 1, y, "6" if i % 2 else "5")
        c.vline(x, y, y + h - 1, "5" if i % 2 else "4")
        c.vline(x + w - 1, y, y + h - 1, "2")
        c.hline(x, x + w - 1, y + h - 1, "2")
    for (x, y) in ((4, 21), (8, 21), (13, 21), (24, 21), (27, 20), (21, 21)):
        c.rect(x, y, 2, 2, "4"); c.set(x, y, "5")
    c.set(16, 9, "1"); c.set(17, 10, "1"); c.set(9, 15, "1")
    return c.outlined()


def weapon_rack():
    """Wooden rack with a spear, a sword and an axe. 32x32, anchor (16, 30)."""
    c = Canvas(32, 32)
    for x in (3, 27):                              # posts
        c.rect(x, 6, 2, 24, "M"); c.vline(x, 6, 29, "N")
    c.rect(2, 9, 28, 2, "N"); c.hline(2, 29, 9, "P"); c.hline(2, 29, 10, "L")
    c.rect(2, 24, 28, 2, "M"); c.hline(2, 29, 24, "N"); c.hline(2, 29, 25, "L")
    c.vline(9, 2, 29, "L"); c.vline(10, 2, 29, "M")                 # spear
    c.rect(9, 0, 2, 3, "D"); c.set(9, 0, "E"); c.set(10, 2, "C")
    c.vline(16, 5, 23, "D"); c.vline(17, 5, 23, "C")                # sword
    c.set(16, 4, "E"); c.hline(14, 19, 23, "S"); c.rect(16, 24, 2, 4, "L")
    c.set(16, 28, "S"); c.set(17, 28, "R")
    c.vline(23, 6, 28, "M"); c.vline(24, 6, 28, "L")                # axe
    c.rect(20, 6, 3, 5, "C"); c.vline(20, 6, 10, "E"); c.set(22, 10, "B")
    c.rect(25, 7, 2, 3, "B")
    return c.outlined()


def armor_stand():
    """A suit of armour on a wooden stand. 16x32, anchor (8, 30)."""
    c = Canvas(16, 32)
    c.vline(7, 16, 29, "M"); c.vline(8, 16, 29, "L")
    c.rect(4, 28, 8, 2, "L"); c.hline(4, 11, 28, "N")
    c.shaded_ellipse(8, 5.5, 3.5, 3.5, ["A", "B", "C", "D", "E"])    # helmet
    c.hline(6, 10, 6, "0"); c.set(8, 7, "0")
    c.rect(4, 10, 8, 9, "C")                                         # breastplate
    for y in range(10, 19):
        c.set(4, y, "D"); c.set(5, y, "D"); c.set(10, y, "B"); c.set(11, y, "A")
    c.hline(4, 11, 10, "E"); c.hline(5, 10, 18, "B")
    c.vline(8, 11, 17, "B")
    c.shaded_ellipse(3, 11, 2.3, 2, ["B", "C", "D"]); c.shaded_ellipse(13, 11, 2.3, 2, ["A", "B", "C"])
    c.rect(5, 19, 6, 3, "G"); c.hline(5, 10, 19, "H")                # tabard skirt
    c.set(7, 14, "S"); c.set(8, 14, "S")
    return c.outlined()


def table():
    """Guard-room table, a jug and a plate on it. 32x24, anchor (16, 22)."""
    c = Canvas(32, 24)
    c.rect(1, 6, 30, 9, "N")                       # top
    for y in (8, 11, 14):
        c.hline(1, 30, y, "M")
    c.hline(1, 30, 6, "P")
    c.rect(1, 15, 30, 3, "M"); c.hline(1, 30, 17, "L")              # apron
    for x in (2, 28):
        c.rect(x, 18, 2, 5, "L"); c.vline(x, 18, 22, "M")
    c.rect(7, 2, 4, 6, "g"); c.vline(7, 2, 7, "h"); c.hline(7, 10, 2, "f")   # jug
    c.ellipse(20, 10, 3.5, 1.6, "5"); c.ellipse(20, 10, 2, 0.8, "4")         # plate
    c.set(24, 8, "d"); c.set(25, 9, "c")                                     # a bone
    return c.outlined()


def shelves():
    """Storage shelves with jars, sacks and bottles. 32x32, anchor (16, 30)."""
    c = Canvas(32, 32)
    c.rect(1, 1, 30, 29, "L")
    c.vline(1, 1, 29, "N"); c.vline(30, 1, 29, "K"); c.hline(1, 30, 1, "P")
    for y in (10, 19, 28):
        c.rect(1, y, 30, 2, "N"); c.hline(1, 30, y, "P")
    r = rng(12)
    for shelf_y in (9, 18, 27):
        x = 3
        while x < 28:
            kind = r.choice(["jar", "jar", "bottle", "sack", "gap"])
            if kind == "jar":
                c.shaded_ellipse(x + 2, shelf_y - 2.5, 2.2, 2.6, ["f", "g", "h"])
                c.hline(x + 1, x + 3, shelf_y - 6, "f")
                x += 6
            elif kind == "bottle":
                c.rect(x, shelf_y - 5, 2, 5, "W"); c.set(x, shelf_y - 4, "Y")
                c.set(x, shelf_y - 7, "M"); c.set(x, shelf_y - 6, "W")
                x += 4
            elif kind == "sack":
                c.shaded_ellipse(x + 3, shelf_y - 3, 3.2, 3.3, ["b", "c", "d"])
                c.set(x + 3, shelf_y - 7, "b")
                x += 7
            else:
                x += 3
    return c.outlined()


def sacks():
    """Two grain sacks. 16x16, anchor (8, 14)."""
    c = Canvas(16, 16)
    c.shaded_ellipse(5.5, 10, 4.5, 4.5, ["b", "c", "d", "e"])
    c.shaded_ellipse(11, 11, 4, 3.8, ["b", "c", "d"])
    c.rect(4, 4, 3, 2, "c"); c.set(5, 5, "M"); c.hline(4, 6, 6, "M")
    c.set(10, 8, "b"); c.set(4, 11, "b")
    return c.outlined()


def altar():
    """Stone altar with a crimson runner and the sun carved in front.
    32x24, anchor (16, 22)."""
    c = Canvas(32, 24)
    c.rect(1, 4, 30, 7, "5")                       # top surface
    c.hline(1, 30, 4, "6"); c.hline(1, 30, 10, "4")
    c.rect(2, 11, 28, 11, "4")                     # front
    c.vline(2, 11, 21, "5"); c.vline(29, 11, 21, "2"); c.hline(2, 29, 21, "2")
    c.rect(12, 4, 8, 7, "H"); c.vline(12, 4, 10, "I"); c.vline(19, 4, 10, "G")
    c.rect(12, 11, 8, 6, "H"); c.vline(19, 11, 16, "G")
    for x in range(12, 20, 2):
        c.set(x, 17, "G")
    for cx in (7.5, 23.5):                         # carved suns, gilt only at the core
        for y in range(13, 20):
            for x in range(int(cx) - 4, int(cx) + 5):
                d = math.hypot(x - cx, y - 19)
                if d < 4.2:
                    c.set(x, y, "6" if x < cx else "3")
                if d < 1.8:
                    c.set(x, y, "S" if x < cx else "R")
    c.hline(3, 28, 20, "3")
    for (x, h) in ((4, 4), (7, 3), (25, 4)):       # candles
        c.rect(x, 4 - h + 2, 2, h, "e"); c.set(x, 4 - h + 1, "T"); c.set(x, 4 - h, "U")
    return c.outlined()


def sarcophagus():
    """Stone coffin with a carved effigy on the lid. 32x24, anchor (16, 22)."""
    c = Canvas(32, 24)
    c.rect(1, 3, 30, 11, "5")                      # lid
    c.hline(1, 30, 3, "6"); c.hline(1, 30, 13, "3")
    c.vline(1, 3, 13, "6"); c.vline(30, 3, 13, "3")
    c.ellipse(6, 8, 2.6, 2.4, "6"); c.set(5, 8, "4"); c.set(7, 8, "4")      # effigy head
    c.rect(9, 6, 17, 5, "6"); c.hline(9, 25, 10, "4"); c.vline(25, 6, 10, "4")
    c.line(12, 8, 22, 8, "4")                      # crossed arms / sword
    c.rect(26, 6, 3, 5, "6")
    c.rect(2, 14, 28, 8, "4")                      # side
    c.hline(2, 29, 14, "3")
    for x in range(4, 28, 6):
        c.rect(x, 16, 4, 4, "3"); c.hline(x, x + 3, 16, "2"); c.vline(x, 16, 19, "5")
    c.hline(2, 29, 21, "2")
    return c.outlined()


def candelabra_frames():
    """Iron candelabrum with three candles, 4 flicker frames. 16x32, anchor (8, 30)."""
    frames = []
    for i in range(4):
        c = Canvas(16, 32)
        c.vline(7, 12, 28, "B"); c.vline(8, 12, 28, "A")
        c.rect(5, 28, 6, 2, "B"); c.hline(5, 10, 28, "C")
        c.hline(2, 13, 12, "B"); c.hline(2, 13, 13, "A")
        c.set(2, 11, "B"); c.set(13, 11, "B")
        for k, x in enumerate((2, 7, 12)):
            h = 4 if k != 1 else 6
            top = 11 - h
            c.rect(x, top, 2, h, "e"); c.vline(x + 1, top, 10, "d")
            flick = [[0, -1, 0], [-1, 0, 1], [1, 0, -1], [0, 1, 0]][i][k]
            fx = x + (1 if flick > 0 else 0)
            c.set(fx, top - 1, "T"); c.set(fx, top - 2, "U" if flick >= 0 else "T")
            c.set(fx + (1 if flick < 0 else 0), top - 3 + (i % 2), "S")
        frames.append(c.outlined())
    return frames


def bars():
    """Iron bars of a cell front. 16x32, anchor (8, 30). Tiles side by side."""
    c = Canvas(16, 32)
    for x in (2, 6, 10, 14):
        c.vline(x, 2, 30, "C")
        c.vline(x + 1, 2, 30, "A")
        for y in range(5, 28, 7):
            c.set(x, y, "D")
    for y in (3, 17, 28):
        c.hline(0, 15, y, "D")
        c.hline(0, 15, y + 1, "B")
        c.hline(0, 15, y + 2, "A")
    c.hline(0, 15, 2, "0")
    c.hline(0, 15, 31, "0")
    for x in (3, 11):                               # rust
        c.set(x, 21, "Q"); c.set(x, 22, "R")
    return c


def bars_broken():
    """The player's cell: bars bent apart and torn out. 16x32, anchor (8, 30)."""
    c = Canvas(16, 32)
    for x, bend in ((2, -1), (14, 1)):
        for y in range(6, 13):
            c.set(x + (bend * (y - 6) // 3), y, "C")
    for x in (2, 10):                               # stubs at the bottom
        c.vline(x, 25, 30, "C"); c.vline(x + 1, 26, 30, "A")
        c.set(x, 25, "D")
    c.line(4, 30, 14, 25, "C")                     # a bar lying on the floor
    c.line(4, 31, 14, 26, "A")
    c.hline(0, 15, 2, "0")
    c.hline(0, 15, 3, "D"); c.hline(0, 15, 4, "B"); c.hline(0, 15, 5, "A")
    return c


def statue_priest():
    """Hooded priest of the dawn holding up a sun disc, on a plinth. 16x32."""
    c = Canvas(16, 32)
    c.rect(2, 23, 12, 7, "4")
    c.hline(2, 13, 23, "6"); c.hline(2, 13, 24, "5")
    c.vline(2, 23, 29, "5"); c.vline(13, 23, 29, "3"); c.hline(2, 13, 29, "3")
    for y in range(9, 23):                          # robe, widening to the hem
        w = 4 + (y - 9) // 3
        for x in range(8 - w, 8 + w):
            ch = "6" if x < 8 - w + 2 else ("3" if x >= 8 + w - 2 else "5")
            c.set(x, y, ch)
    for y in (13, 17, 21):
        c.set(9, y, "4"); c.set(10, y + 1, "4")
    c.shaded_ellipse(8, 8, 3.2, 3.4, ["3", "4", "5", "6"])  # hood
    c.rect(7, 8, 3, 3, "2"); c.set(7, 9, "1")
    c.ellipse(8, 3, 3, 3, "6"); c.ellipse(8, 3, 1.8, 1.8, "7")   # sun disc
    c.set(9, 4, "5")
    c.set(4, 4, "6"); c.set(12, 4, "6"); c.set(8, -1, "6")
    c.vline(5, 6, 10, "5"); c.vline(11, 6, 10, "4")             # raised arms
    return c.outlined()


def obelisk():
    """Weathered obelisk with the sun at its tip. 16x48, anchor (8, 46)."""
    c = Canvas(16, 48)
    for y in range(4, 40):
        half = 2.5 + (y - 4) * 0.06
        for x in range(16):
            dx = x + 0.5 - 8
            if abs(dx) <= half:
                c.set(x, y, "6" if dx < -half + 1.5 else ("3" if dx > half - 1.5 else "5"))
    for y in range(0, 5):                           # pyramidion
        for x in range(16):
            if abs(x + 0.5 - 8) <= (y + 1) * 0.6:
                c.set(x, y, "T" if x < 8 else "S")
    c.ellipse(8, 10, 1.6, 1.6, "R"); c.set(7, 9, "S")
    for y in range(14, 36, 4):                      # glyphs
        c.set(7, y, "3"); c.set(8, y + 1, "3"); c.set(7, y + 2, "4")
    c.rect(3, 40, 10, 6, "4"); c.hline(3, 12, 40, "6"); c.vline(12, 40, 45, "2")
    c.hline(3, 12, 45, "2"); c.vline(3, 40, 45, "5")
    for (x, y) in ((5, 30), (6, 31), (10, 22), (9, 36), (4, 39), (11, 38)):  # moss
        c.set(x, y, "X")
    c.set(10, 37, "W"); c.set(5, 38, "W")
    return c.outlined()


def pier_broken():
    """Stump of a collapsed brick pier. 32x32, anchor (16, 30)."""
    c = Canvas(32, 32)
    top = [12, 10, 9, 9, 8, 10, 11, 9, 7, 6, 8, 9, 10, 8, 7, 9, 11, 12, 10, 9,
           11, 13, 12, 14, 13, 12, 14, 15, 13, 14, 16, 15]
    for x in range(2, 30):
        for y in range(top[x], 30):
            row = (y - 2) // 4
            off = 0 if row % 2 == 0 else 4
            ch = "2" if (y - 2) % 4 == 3 or (x + off) % 8 == 7 else "4"
            if ch == "4" and (y - 2) % 4 == 0:
                ch = "5"
            if x > 22 and ch == "4":
                ch = "3"
            c.set(x, y, ch)
        c.set(x, top[x], "6")
    c.hline(2, 29, 29, "1")
    for (x, y) in ((1, 30), (30, 29), (5, 30), (27, 30)):
        c.set(x, y, "4")
    for (x, y) in ((6, 20), (7, 21), (20, 24), (25, 18)):
        c.set(x, y, "X")
    return c.outlined()


def light_shaft():
    """A beam of daylight falling in from above (drawn additively). 32x64."""
    c = Canvas(32, 64)
    for y in range(64):
        x0 = 9 - y * 0.08
        x1 = 22 + y * 0.08
        for x in range(32):
            if x0 <= x <= x1:
                fade = 1.0 - y / 64.0
                edge = min(x - x0, x1 - x) / 4.0
                v = fade * min(1.0, edge) * 16
                if BAYER4[y % 4][x % 4] < v:
                    c.set(x, y, "U" if v > 9 else "9")
    for (x, y) in ((12, 20), (18, 33), (15, 45), (20, 12), (11, 38)):  # dust motes
        c.set(x, y, "U")
    return c
