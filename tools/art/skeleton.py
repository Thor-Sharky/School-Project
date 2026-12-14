"""Skeleton warrior. Same 16x24-in-32x32 rig as the knight (anchor 16, 28).
Palette: bone b-e, arcane i-l (tattered cloth), crimson I (eye glints)."""
import math

from canvas import Canvas
from humanoid import Rig, CELL, BODY_X, BODY_Y

DOWN = Canvas.from_ascii([
    "................",
    "................",
    ".....eeeedd.....",
    "....eeeeeddc....",
    "....eeeeeddc....",
    "....e11ed11c....",
    "....e1Ied1Ic....",
    "....eed11ddc....",
    ".....dedcdc.....",
    "......cbcb......",
    ".......bb.......",
    "...eddcbbcddc...",
    "..ed.eddddc.dc..",
    "..ed.11dc11.dc..",
    "..dc.eddddc.cb..",
    "..dc.11dc11.cb..",
    "..cb..eddc..cb..",
    "..ed.jkddkj.ed..",
    ".....ed..dc.....",
    ".....ed..dc.....",
    ".....dc..cb.....",
    ".....ed..dc.....",
    "....eed..dcc....",
    "................",
])

UP = Canvas.from_ascii([
    "................",
    "................",
    ".....eeeedd.....",
    "....eeeeeddc....",
    "....eeeeeddc....",
    "....eeeeeddc....",
    "....eeeedddc....",
    "....eeeddddc....",
    ".....dddccc.....",
    "......cbcb......",
    ".......bb.......",
    "...eddcbbcddc...",
    "..ed.ed11dc.dc..",
    "..ed.1dbd1c.dc..",
    "..dc.ed11dc.cb..",
    "..dc.1dbc1c.cb..",
    "..cb..edcc..cb..",
    "..ed.jjkkjj.ed..",
    ".....ed..dc.....",
    ".....ed..dc.....",
    ".....dc..cb.....",
    ".....ed..dc.....",
    "....eed..dcc....",
    "................",
])

SIDE = Canvas.from_ascii([
    "................",
    "................",
    "......eeed......",
    ".....eeeeddc....",
    ".....eeeeedc....",
    ".....eeee11c....",
    ".....eeed1Ic....",
    "......eddd11....",
    "......dcdedc....",
    ".......cbcb.....",
    ".......bb.......",
    "......edcbc.....",
    "......ed1dc.....",
    "......eddde.....",
    "......ed1de.....",
    "......eddcd.....",
    ".......edcc.....",
    "......jkddj.....",
    ".......ed.......",
    ".......ed.......",
    ".......dc.......",
    ".......ed.......",
    ".......eedd.....",
    "................",
])

_LEGS_A = [
    "......jkddj.....",
    "......ed..dc....",
    ".....ed....dc...",
    ".....dc....cb...",
    "....ed......dc..",
    "...eed......dcc.",
]
_LEGS_PASS = [
    "......jkddj.....",
    ".......ed.......",
    ".......ed.......",
    ".......dc.......",
    ".......ed.......",
    ".......eedd.....",
]
_LEGS_B = [
    "......jkddj.....",
    "......dc..ed....",
    ".....dc....ed...",
    ".....cb....dc...",
    "....dc......ed..",
    "...dcc.....eed..",
]


def _legs(rows):
    return Canvas.from_ascii(["................"] * 17 + rows + ["................"])


SIDE_WALK_LEGS = [_legs(_LEGS_A), _legs(_LEGS_PASS), _legs(_LEGS_B), _legs(_LEGS_PASS)]


def rusty_blade(hx, hy, ang, length=9):
    c = Canvas(32, 32)
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    for t in range(2, length + 1):
        x, y = hx + dx * t, hy + dy * t
        c.set(round(x + px * 0.6), round(y + py * 0.6), "4")
    for t in range(2, length + 1):
        x, y = hx + dx * t, hy + dy * t
        ch = "7" if t < length else "8"
        if t in (4, 7):
            ch = "R"           # rust spots
        c.set(round(x), round(y), ch)
    for s in (-1, 0, 1):
        c.set(round(hx + dx * 1.5 + px * s), round(hy + dy * 1.5 + py * s), "Q")
    c.set(round(hx), round(hy), "d")
    c.set(round(hx - dx), round(hy - dy), "L")
    return c


RIG = Rig(DOWN, UP, SIDE, SIDE_WALK_LEGS)


def death_frames():
    """Flash, then the skeleton collapses into a bone pile column by column."""
    base = RIG.compose("down")
    frames = [base.silhouette("9").outlined()]
    # final pile: per column, stack opaque pixels on the ground (row 27)
    ground = 27
    pile = Canvas(CELL, CELL)
    targets = {}
    for x in range(CELL):
        col = [(y, base.get(x, y)) for y in range(CELL) if base.get(x, y) != "."]
        # keep roughly a third of each column so the pile is low and wide
        col = col[::3]
        for i, (y, ch) in enumerate(reversed(col)):
            targets[(x, y)] = ground - i
    # spread the pile sideways a little
    for t in (0.35, 0.7, 1.0):
        f = Canvas(CELL, CELL)
        for (x, y), ty in targets.items():
            spread = round((x - 16) * 0.25 * t)
            ny = round(y + (ty - y) * t)
            f.set(x + spread, ny, base.get(x, y))
        frames.append(f.outlined())
    pile = frames[-1]
    frames.append(pile.shaded(-1))
    frames.append(pile.shaded(-2).dissolve(0.5, seed=3))
    return frames
