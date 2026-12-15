"""The Bone Warden: a crowned, horned skeleton warlord in rusted plate with a
crimson tabard and a giant cleaver. Front view, 48x48 cells, anchor (24, 44).

Built from shaded shapes so every pose (sweep, slam, roar) is a re-posed arm and
blade on the same body. The sprite faces the camera; sweeps that go to the
knight's right use flip_h in game. Palette: bone b-e, steel A-E (rusted), ember
Q-U (crown, rust), crimson F-J (tabard, eyes), wood K-P (grip).
"""
import math

from canvas import Canvas
from enemies2 import _poly

CELL = 64
ANCHOR = (32, 62)
# The body is authored in a 48x48 frame of reference; layers shift it into the
# 64x64 cell so a raised cleaver never leaves the frame.
OX, OY = 8, 18


class _Layer(Canvas):
    def set(self, x, y, ch):
        Canvas.set(self, int(x) + OX, int(y) + OY, ch)

    def get(self, x, y):
        return Canvas.get(self, x + OX, y + OY)

    def opaque(self, x, y):
        return Canvas.opaque(self, x + OX, y + OY)


def _thick(c, x0, y0, x1, y1, ch, edge=None):
    for x, y in c.line_points(x0, y0, x1, y1):
        c.set(x, y, ch)
        c.set(x + 1, y, edge or ch)


def _cleaver(c, hx, hy, ang, length=21, smear_from=None):
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    if smear_from is not None:
        for k in range(10):
            f = 0.2 + 0.7 * k / 9
            a = smear_from + (ang - smear_from) * f
            ax, ay = math.cos(a), math.sin(a)
            for t in range(10, length + 1):
                c.set(round(hx + ax * t), round(hy + ay * t), "D" if f > 0.6 else "C")
    # grip + guard
    for t in range(-3, 2):
        c.set(round(hx + dx * t), round(hy + dy * t), "L" if t < 0 else "M")
    for s in range(-3, 4):
        c.set(round(hx + dx * 2 + px * s), round(hy + dy * 2 + py * s), "R" if abs(s) < 3 else "Q")
    # blade: widening toward a squared tip
    blade = []
    for t in (3, length):
        w = 2.0 if t == 3 else 4.5
        blade.append((hx + dx * t + px * w, hy + dy * t + py * w))
    for t in (length, 3):
        w = 1.5 if t == 3 else 3.0
        blade.append((hx + dx * t - px * w, hy + dy * t - py * w))
    _poly(c, [(x + 0.5, y + 0.5) for x, y in blade], "C")
    for t in range(4, length + 1):       # bright cutting edge, dark spine
        c.set(round(hx + dx * t + px * (2.0 + 2.5 * (t - 3) / (length - 3))),
              round(hy + dy * t + py * (2.0 + 2.5 * (t - 3) / (length - 3))), "E")
        c.set(round(hx + dx * t - px * (1.5 + 1.5 * (t - 3) / (length - 3))),
              round(hy + dy * t - py * (1.5 + 1.5 * (t - 3) / (length - 3))), "B")
    for t in (8, 14, 17):               # rust
        c.set(round(hx + dx * t), round(hy + dy * t), "R")
    c.set(round(hx + dx * (t - 2) + px), round(hy + dy * (t - 2) + py), "Q")
    return (round(hx + dx * length), round(hy + dy * length))


def warden(right=(38, 31), blade=math.radians(95), left=(10, 31), dy=0, legs=(0, 0),
           mouth=0, smear_from=None, glint=False, crouch=0):
    """right/left = hand positions, blade = cleaver angle (0 = right, +cw)."""
    body = _Layer(CELL, CELL)
    front = _Layer(CELL, CELL)
    behind = _Layer(CELL, CELL)
    oy = dy + crouch
    # ---- legs (bone) with greaves and sabatons
    for lx, ld in ((18, legs[0]), (28, legs[1])):
        _thick(body, lx, 34 + oy, lx, 40 + ld, "d", "c")
        body.rect(lx - 1, 37 + ld + min(crouch, 1), 4, 5 - min(crouch, 1), "B")
        body.rect(lx - 1, 37 + ld, 1, 4, "C")
        body.rect(lx - 2, 42 + ld, 6, 2, "A")
        body.rect(lx - 1, 42 + ld, 2, 1, "C")
    # ---- tabard (crimson, ragged hem) and belt
    tab = [(19, 30 + oy), (29, 30 + oy), (31, 41 + oy), (17, 41 + oy)]
    _poly(body, tab, "H")
    _poly(body, [(19, 30 + oy), (23, 30 + oy), (21, 41 + oy), (17, 41 + oy)], "G")
    for x in range(18, 31, 2):
        body.set(x, 40 + oy, ".")
    body.set(25, 34 + oy, "I")
    body.set(26, 35 + oy, "I")
    body.rect(18, 29 + oy, 13, 2, "L")
    body.rect(23, 29 + oy, 3, 2, "T")
    # ---- ribcage under a rusted breastplate
    for y in range(20, 29):
        w = 7 if y < 27 else 5
        for x in range(24 - w, 24 + w + 1):
            body.set(x, y + oy, "1")
        if y % 2 == 0:
            for x in range(24 - w, 24 + w + 1):
                body.set(x, y + oy, "d" if x < 24 else "c")
    for y in range(20, 29):
        body.set(24, y + oy, "c")
    body.rect(17, 17 + oy, 15, 4, "B")
    body.rect(18, 17 + oy, 6, 1, "C")
    body.rect(18, 18 + oy, 3, 1, "D")
    body.set(27, 19 + oy, "R")
    body.set(20, 20 + oy, "R")
    # ---- head: skull, crown, horns
    hx, hy = 24, 11 + oy
    body.shaded_ellipse(hx, hy, 5.5, 6.0, "bcde")
    for ex in (21, 26):
        body.rect(ex, hy - 1, 2, 3, "1")
        body.set(ex + (1 if ex < 24 else 0), hy, "I")
    body.set(ex - 4, hy - 1, "J")
    body.set(24, hy + 2, "1")
    jaw = hy + 4 + mouth
    body.rect(20, jaw, 9, 2, "d")
    body.rect(20, jaw + 1, 9, 1, "c")
    for x in range(21, 28, 2):
        body.set(x, jaw - 1 if mouth else jaw, "e")
        if mouth:
            body.set(x + 1, jaw - 1, "1")
    if mouth:
        body.rect(21, hy + 4, 7, mouth - 1 if mouth > 1 else 1, "1")
    body.rect(18, hy - 6, 13, 2, "R")
    body.rect(19, hy - 6, 11, 1, "S")
    for x in (18, 21, 24, 27, 30):
        body.set(x, hy - 7, "S")
        body.set(x, hy - 8, "T")
    for side in (-1, 1):
        pts = [(24 + side * 6, hy - 3), (24 + side * 9, hy - 5), (24 + side * 11, hy - 8),
               (24 + side * 11, hy - 11)]
        for i in range(len(pts) - 1):
            for x, y in body.line_points(*pts[i], *pts[i + 1]):
                body.set(x, y, "e" if i < 2 else "d")
                body.set(x, y + 1, "c")
    # ---- pauldrons with bone spikes
    for sx in (13, 35):
        body.shaded_ellipse(sx, 18 + oy, 6.0, 4.5, "ABCD")
        body.set(sx - 2 + (0 if sx < 24 else 3), 17 + oy, "R")
        for k in (-3, 0, 3):
            body.set(sx + k, 13 + oy, "e")
            body.set(sx + k, 14 + oy, "d")
    # ---- arms: bone from the pauldron to the gauntlet
    for (sx, sy), (hx2, hy2) in (((12, 21 + oy), left), ((36, 21 + oy), right)):
        ex, ey = (sx + hx2) / 2 + (-2 if sx < 24 else 2), (sy + hy2) / 2
        _thick(front, sx, sy, ex, ey, "d", "c")
        _thick(front, ex, ey, hx2, hy2, "d", "c")
        front.rect(round(hx2) - 1, round(hy2) - 1, 4, 3, "B")
        front.set(round(hx2) - 1, round(hy2) - 1, "C")
    # ---- cleaver (held in the right hand)
    blade_layer = _Layer(CELL, CELL)
    tip = _cleaver(blade_layer, right[0] + 1, right[1], blade, smear_from=smear_from)
    if glint:
        for k in (1, 2):
            for x, y in ((tip[0] + k, tip[1]), (tip[0] - k, tip[1]),
                         (tip[0], tip[1] + k), (tip[0], tip[1] - k)):
                blade_layer.set(x, y, "U" if k == 1 else "T")
        blade_layer.set(*tip, "9")
    if math.sin(blade) < -0.3:
        behind.a[blade_layer.a != 0] = blade_layer.a[blade_layer.a != 0]
    else:
        front.a[blade_layer.a != 0] = blade_layer.a[blade_layer.a != 0]
    out = Canvas(CELL, CELL)
    out.blit(behind, 0, 0)
    out.blit(body, 0, 0)
    out.blit(front, 0, 0)
    return out


R = math.radians


def idle():
    return [warden(dy=d).outlined() for d in (0, 0, 1, 1)]


def walk():
    return [warden(dy=d, legs=l, right=(38, 31 + d)).outlined()
            for d, l in ((0, (0, 0)), (-1, (-2, 0)), (0, (0, 0)), (-1, (0, -2)))]


# Sweep: chamber right (glint), cut across the front to the left.
SWEEP_MS = [600, 50, 120, 250, 350]


def sweep():
    return [
        warden(right=(40, 16), blade=R(-40), left=(12, 28), glint=True, dy=-1).outlined(),
        warden(right=(30, 30), blade=R(150), left=(12, 30), smear_from=R(-40)).outlined(),
        warden(right=(16, 31), blade=R(185), left=(10, 33), crouch=1).outlined(),
        warden(right=(14, 34), blade=R(130), left=(10, 34), crouch=1).outlined(),
        warden(right=(30, 32), blade=R(100), left=(11, 32)).outlined(),
    ]


# Slam: cleaver overhead (long rise), smash, stuck in the floor (punish), pull.
SLAM_MS = [700, 50, 200, 450, 250]


def slam():
    return [
        warden(right=(27, 4), blade=R(-95), left=(21, 5), dy=-2, glint=True).outlined(),
        warden(right=(26, 28), blade=R(88), left=(22, 28), smear_from=R(-95)).outlined(),
        warden(right=(25, 33), blade=R(90), left=(22, 33), crouch=3).outlined(),
        warden(right=(25, 33), blade=R(90), left=(22, 33), crouch=3, dy=0).outlined(),
        warden(right=(31, 30), blade=R(70), left=(14, 31), crouch=1).outlined(),
    ]


ROAR_MS = [200, 450, 450]


def roar():
    return [
        warden(right=(40, 24), blade=R(20), left=(8, 24), dy=-1, mouth=1).outlined(),
        warden(right=(43, 15), blade=R(-30), left=(5, 15), dy=-2, mouth=3).outlined(),
        warden(right=(43, 16), blade=R(-25), left=(5, 16), dy=-2, mouth=2).outlined(),
    ]


def death():
    base = warden(crouch=0)
    frames = [base.silhouette("9").outlined(),
              warden(crouch=3, mouth=2, right=(36, 36), blade=R(60)).outlined(),
              warden(crouch=6, mouth=2, right=(34, 40), blade=R(10), left=(12, 40)).outlined()]
    kneel = warden(crouch=6, right=(34, 40), blade=R(10), left=(12, 40))
    ground = 44 + OY
    for t in (0.4, 0.75, 1.0):
        f = Canvas(CELL, CELL)
        for y in range(CELL):
            for x in range(CELL):
                ch = kneel.get(x, y)
                if ch == ".":
                    continue
                ty = ground - (ground - y) * 0.3
                ny = round(y + (ty - y) * t)
                f.set(x + round((x - 24 - OX) * 0.3 * t), min(ny, ground), ch)
        frames.append(f.outlined())
    pile = frames[-1]
    frames.append(pile.shaded(-1))
    frames.append(pile.shaded(-2).dissolve(0.5, seed=5))
    return frames
