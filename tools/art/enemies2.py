"""v2 enemy roster art: skeleton archer + bow + arrows, bat, crimson acid puddle,
and the telegraph effects (notice "!", weapon glint).

Same palette and rules as v1: 1px dark outline on characters, light from the
top-left, no outline on ground decals and light effects.
"""
import math

from canvas import Canvas
from humanoid import Rig, DIR_VEC
import skeleton


# --------------------------------------------------------------- archer bodies
def _overlay(base, rows):
    c = base.copy()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                c.set(x, y, ch)
    return c


# A pointed arcane hood frames the skull (silhouette differs from the bruiser).
_HOOD_DOWN = [
    "................",
    "......jkkj......",
    ".....jkllkj.....",
    "....jkllllkj....",
    "...jkkllllkkj...",
    "...jk......kj...",
    "...jk......kj...",
    "...jj......jj...",
    "....j......j....",
    "................",
    "................",
    "............LM..",
    "............LM..",
]
_HOOD_UP = [
    "................",
    "......jkkj......",
    ".....jkllkj.....",
    "....jkllllkj....",
    "...jkkllllkkj...",
    "...jkklllkkkj...",
    "...jkkkllkkkj...",
    "...jjkkkkkkjj...",
    "....jjkkkkjj....",
    "......jjjj..c...",
    "...........cI...",
    ".........LMI.....",
    ".........LM.....",
    ".........LM.....",
    ".........LM.....",
    ".........KL.....",
]
_HOOD_SIDE = [
    "................",
    ".....jkkj.......",
    "....jkllkj......",
    "...jkllllkj.....",
    "...jklllllk.....",
    "...jkkl.........",
    "...jkk..........",
    "...jjk..........",
    "....jj..........",
    "...cI...........",
    "...IM...........",
    "....LM..........",
    "....LM..........",
    "....LM..........",
    "....KL..........",
]


def _fit(rows):
    return [(r + "................")[:16] for r in rows]


ARCHER_DOWN = _overlay(skeleton.DOWN, _fit(_HOOD_DOWN))
ARCHER_UP = _overlay(skeleton.UP, _fit(_HOOD_UP))
ARCHER_SIDE = _overlay(skeleton.SIDE, _fit(_HOOD_SIDE))
ARCHER_RIG = Rig(ARCHER_DOWN, ARCHER_UP, ARCHER_SIDE, skeleton.SIDE_WALK_LEGS)


def bow(d, draw=0.0, arrow=False, lean=0):
    """32x32 overlay: a short bow held toward `d`. draw 0..1 pulls the string
    back toward the archer; negative = string snapped forward (release)."""
    c = Canvas(32, 32)
    vx, vy = DIR_VEC[d]
    px, py = -vy, vx
    cx, cy = 16 - vx * lean, 17 - vy * lean
    gx, gy = cx + vx * 6, cy + vy * 5
    pts = []
    for s in range(-5, 6):
        bend = (abs(s) / 5.0) ** 2 * 2.0
        pts.append((round(gx + px * s - vx * bend), round(gy + py * s - vy * bend)))
    for i, (x, y) in enumerate(pts):
        c.set(x, y, "N" if 4 <= i <= 6 else "M")
    pull = 2.0 + draw * 4.0
    nx, ny = gx - vx * pull, gy - vy * pull
    for tx, ty in (pts[0], pts[-1]):
        for x, y in c.line_points(tx, ty, nx, ny):
            if not c.opaque(x, y):
                c.set(x, y, "d")
    if arrow:
        for t in range(0, 9):
            c.set(round(nx + vx * t), round(ny + vy * t), "8" if t >= 7 else "N")
        c.set(round(nx - vx), round(ny - vy), "I")
    return c


def _with_bow(d, cell, b):
    if d == "up":            # held in front of the archer, i.e. behind it on screen
        out = Canvas(32, 32)
        out.blit(b, 0, 0)
        out.blit(cell, 0, 0)
        return out
    cell = cell.copy()
    cell.blit(b, 0, 0)
    return cell


def archer_idle(d):
    return ARCHER_RIG.idle_frames(d, lambda dd, i, f: _with_bow(dd, f, bow(dd)))


def archer_walk(d):
    return ARCHER_RIG.walk_frames(d, lambda dd, i, f: _with_bow(dd, f, bow(dd)))


def archer_draw(d):
    """Telegraph: raise, half draw, full draw (arrow nocked, held)."""
    out = []
    for draw, lean in ((0.3, 0), (0.7, 1), (1.0, 1)):
        vx, vy = DIR_VEC[d]
        body = ARCHER_RIG.compose(d, dx=-vx * lean, head_dy=-vy * lean if vy else 0)
        out.append(_with_bow(d, body, bow(d, draw, True, lean)).outlined())
    return out


def archer_shoot(d):
    """Release (string snaps forward, recoil) and recover."""
    vx, vy = DIR_VEC[d]
    rel = ARCHER_RIG.compose(d, dx=-vx, head_dy=-vy if vy else 0)
    rec = ARCHER_RIG.compose(d)
    return [_with_bow(d, rel, bow(d, -0.4, False, 1)).outlined(),
            _with_bow(d, rec, bow(d, 0.0)).outlined()]


def archer_death():
    # reuse the skeleton's collapse with the hooded body
    old = skeleton.RIG
    skeleton.RIG = ARCHER_RIG
    try:
        frames = skeleton.death_frames()
    finally:
        skeleton.RIG = old
    return frames


# ---------------------------------------------------------------------- arrows
ARROW_DIRS = 16


def arrow_frame(k):
    """16x16 arrow pointing at angle k * 22.5 deg (0 = right, clockwise)."""
    c = Canvas(16, 16)
    a = math.radians(k * 360.0 / ARROW_DIRS)
    dx, dy = math.cos(a), math.sin(a)
    px, py = -dy, dx
    cx, cy = 7.5, 7.5
    for t in range(-5, 4):
        c.set(round(cx + dx * t), round(cy + dy * t), "N")
    for t, ch in ((4, "D"), (5, "E")):
        c.set(round(cx + dx * t), round(cy + dy * t), ch)
    for s in (-1, 1):
        c.set(round(cx + dx * 3.6 + px * s), round(cy + dy * 3.6 + py * s), "C")
        c.set(round(cx - dx * 4.5 + px * s), round(cy - dy * 4.5 + py * s), "I")
    return c.outlined()


# ------------------------------------------------------------------------- bat
def _poly(c, pts, ch):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(int(min(xs)), int(max(xs)) + 1):
            px, py = x + 0.5, y + 0.5
            inside = False
            j = len(pts) - 1
            for i in range(len(pts)):
                xi, yi = pts[i]
                xj, yj = pts[j]
                if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                    inside = not inside
                j = i
            if inside:
                c.set(x, y, ch)


# right wing: (tip, trailing edge points) per pose; the left wing mirrors it
_WINGS = {
    "up": ((22, 2), [(20, 8), (17, 10)]),
    "mid": ((23, 9), [(20, 13), (16, 13)]),
    "down": ((21, 18), [(18, 16), (15, 14)]),
    "spread": ((23, 3), [(22, 10), (18, 12)]),
    "fold": ((18, 17), [(16, 16), (15, 15)]),
}


# value scheme (membrane, leading edge, rib, body ramp); see docs/VALUE_AUDIT.md
BAT_VALUES = ("k", "l", "j", "jkll")


def bat(pose, mouth=False, dy=0):
    c = Canvas(24, 24)
    tip, trail = _WINGS[pose]
    for side in (1, -1):
        def m(p):
            return (12 + (p[0] - 12) * side, p[1] + dy)
        sh_top, sh_bot = m((13.5, 9)), m((13.5, 13))
        wing = [sh_top, m(tip)] + [m(p) for p in trail] + [sh_bot]
        # v2 value pass (docs/VALUE_AUDIT.md): four schemes were measured in
        # the cistern; the lighter one (k membranes, l leading edge, j rib,
        # jkll body) was the only one to separate from lit water
        membrane, edge, rib, body = BAT_VALUES
        _poly(c, wing, membrane)
        for x, y in c.line_points(sh_top[0], sh_top[1], m(tip)[0], m(tip)[1]):
            c.set(x, y, edge)
        for p in trail[:1]:
            q = m(p)
            for x, y in c.line_points(sh_top[0], sh_top[1] + 1, q[0], q[1]):
                if c.get(x, y) == membrane:
                    c.set(x, y, rib)
    c.shaded_ellipse(12, 11.5 + dy, 3.5, 4.5, body)
    for ex in (10, 13):                         # ears
        c.set(ex, 6 + dy, "l")
        c.set(ex + (0 if ex < 12 else 1) - (1 if ex < 12 else 0), 7 + dy, "k")
    c.set(10, 10 + dy, "J" if mouth else "I")   # eyes
    c.set(13, 10 + dy, "J" if mouth else "I")
    if mouth:
        c.rect(11, 12 + dy, 2, 2, "1")
        c.set(11, 12 + dy, "e")
        c.set(12, 12 + dy, "e")
    return c


def bat_fly():
    return [bat(p).outlined() for p in ("up", "mid", "down", "mid")]


def bat_screech():
    return [bat("spread", True).outlined(), bat("spread", True, -1).outlined()]


def bat_swoop():
    return [bat("fold").outlined(), bat("fold", False, 1).outlined()]


def bat_hurt():
    return [bat("mid").silhouette("9").outlined(), bat("down", True).outlined()]


def bat_death():
    f0 = bat("mid").silhouette("9").outlined()
    f1 = bat("down", True, 2).outlined()
    f2 = bat("fold", False, 4).outlined()
    f3 = bat("fold", False, 6).shaded(-1).dissolve(0.5, seed=4)
    return [f0, f1, f2, f3]


# ----------------------------------------------------------------- acid puddle
def acid(i):
    """32x16 ground decal. Frames 0-1 spread, 2-4 bubble (loop)."""
    c = Canvas(32, 16)
    rx, ry = [(4.0, 2.0), (7.0, 3.2), (9.5, 4.0), (9.5, 4.0), (9.5, 4.0)][i]
    c.ellipse(16, 8, rx + 1, ry + 0.8, "F")
    c.ellipse(16, 8, rx, ry, "G")
    c.ellipse(15.5, 7.5, rx * 0.7, ry * 0.6, "H")
    if i >= 2:
        bubbles = [[(12, 7), (19, 9)], [(14, 8), (20, 7), (10, 9)], [(17, 6), (12, 9)]][i - 2]
        for x, y in bubbles:
            c.set(x, y, "J")
            c.set(x, y - 1, "I")
        c.set(13, 6, "I")
    return c


# ------------------------------------------------------------- telegraph FX
def alert(i):
    """8x16 "!" that pops above an enemy that has noticed the knight."""
    c = Canvas(8, 16)
    if i == 0:
        c.rect(3, 9, 2, 2, "T")
    else:
        top = 3 if i < 3 else 4
        c.rect(3, top, 2, 7 - (top - 3), "T")
        c.set(3, top, "U")
        c.rect(3, 12, 2, 2, "T")
    out = c.outlined()
    return out.dissolve(0.5, seed=1) if i == 3 else out


def glint(i):
    """16x16 star: the eye/blade glint that marks an incoming attack."""
    c = Canvas(16, 16)
    arm = [1, 3, 5, 3, 1][i]
    for k in range(1, arm + 1):
        ch = "U" if k <= arm // 2 + 1 else "T"
        for x, y in ((8 + k, 8), (8 - k, 8), (8, 8 + k), (8, 8 - k)):
            c.set(x, y, ch)
    if i == 2:
        for x, y in ((9, 9), (7, 7), (9, 7), (7, 9)):
            c.set(x, y, "U")
    c.set(8, 8, "9")
    return c
