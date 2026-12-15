"""Effects: shadows, sword slashes, hit sparks, smoke, sparkles, light textures."""
import math

from canvas import Canvas, BAYER4


def shadow(w=12, h=5):
    c = Canvas(16, 8)
    c.ellipse(8, 4, w / 2, h / 2, "1")
    return c

DIR_ANGLE = {"right": 0.0, "down": 90.0, "left": 180.0, "up": 270.0}
DIR_SIGN = {"right": 1, "down": 1, "left": -1, "up": -1}

# (rel_start, rel_end, r_in, r_out, dissolve) per frame, matching the knight's
# sword sweep (wind-up -> swing -> strike -> recover).
SLASH_FRAMES = [
    (-110, -70, 10, 12, 0.0),
    (-100, -15, 8, 14, 0.0),
    (-75, 45, 7, 15, 0.0),
    (-15, 60, 10, 14, 0.5),
]


# v2 combo trails, one spec per knight frame (None = no trail on that frame).
# Forehand slash: rel angles follow the knight's SLASH_KEYS sweep.
SLASH1_FRAMES = [None, (-115, -35, 8, 14, 0.0), (-85, 25, 7, 15, 0.0),
                 (-25, 70, 9, 15, 0.35), (30, 75, 11, 14, 0.7)]
# Back-slash: the same crescent cut the other way round (mirrored sign).
SLASH2_FRAMES = [None, (-80, -20, 8, 14, 0.0), (-60, 45, 7, 15, 0.0),
                 (-5, 100, 9, 15, 0.35), (50, 105, 11, 14, 0.7)]


def combo_slash_frame(d, spec, reverse=False):
    if spec is None:
        return Canvas(32, 32)
    return _crescent(d, spec, -DIR_SIGN[d] if reverse else DIR_SIGN[d])


def slash_frame(d, i):
    """Crescent sword trail. No outline: it reads as light."""
    return _crescent(d, SLASH_FRAMES[i], DIR_SIGN[d])


# Bone Warden sweep: one big crescent per frame (64x64, centred on the boss).
BOSS_SWEEP_FRAMES = [(-100, -20, 16, 28, 0.0), (-80, 40, 14, 30, 0.0),
                     (-20, 80, 18, 30, 0.35), (40, 90, 22, 29, 0.7)]


def boss_sweep_frame(d, i):
    return _crescent(d, BOSS_SWEEP_FRAMES[i], DIR_SIGN[d], 64)


def _crescent(d, spec, sgn, size=32):
    a0, a1, r_in, r_out, dis = spec
    c = Canvas(size, size)
    cx, cy = size / 2.0, size / 2.0
    base = DIR_ANGLE[d]
    for y in range(size):
        for x in range(size):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = math.hypot(dx, dy)
            ang = math.degrees(math.atan2(dy, dx))
            rel = (sgn * (ang - base) + 540.0) % 360.0 - 180.0
            if rel < a0 or rel > a1:
                continue
            t = (rel - a0) / (a1 - a0)          # 0 = tail, 1 = leading edge
            inner = r_out - (r_out - r_in) * (0.25 + 0.75 * t)
            if r < inner or r > r_out:
                continue
            depth = (r_out - r) / max(1.0, r_out - inner)   # 0 at outer edge
            if t < 0.2:
                ch = "C" if depth > 0.5 else "D"
            elif depth < 0.34:
                ch = "9"
            elif depth < 0.67:
                ch = "E"
            else:
                ch = "D"
            c.set(x, y, ch)
    if dis > 0:
        c = c.dissolve(dis, seed=1)
    return c


def hit_spark(i):
    c = Canvas(16, 16)
    cx, cy = 8, 8
    if i == 0:
        c.rect(7, 7, 2, 2, "9")
        for p in [(6, 7), (9, 8), (7, 6), (8, 9)]:
            c.set(*p, "U")
    elif i == 1:
        for k in range(-5, 6):
            ch = "9" if abs(k) < 2 else ("U" if abs(k) < 4 else "T")
            c.set(cx + k, cy, ch)
            c.set(cx, cy + k, ch)
        for k in range(-3, 4):
            ch = "U" if abs(k) < 2 else "S"
            c.set(cx + k, cy + k, ch)
            c.set(cx + k, cy - k, ch)
        c.rect(7, 7, 3, 3, "9")
    elif i == 2:
        for k in (-6, -5, 5, 6):
            c.set(cx + k, cy, "T")
            c.set(cx, cy + k, "T")
        for k in (-4, 4):
            c.set(cx + k, cy + k, "S")
            c.set(cx + k, cy - k, "S")
        c.set(cx, cy, "U")
    else:
        for p in [(1, 8), (15, 8), (8, 1), (8, 15), (3, 3), (13, 13), (13, 3), (3, 13)]:
            c.set(*p, "R")
    return c


def poof(i):
    """Enemy death smoke (24x24, 6 frames)."""
    c = Canvas(24, 24)
    puffs = [(-4, 2, 1.0), (4, 3, 0.9), (0, -3, 1.1), (-3, -4, 0.7), (5, -3, 0.75)]
    grow = [2.5, 4.5, 5.5, 6.0, 6.0, 5.0][i]
    rise = [0, 0, -1, -2, -3, -4][i]
    for k, (px, py, s) in enumerate(puffs):
        r = grow * s
        cx, cy = 12 + px * (0.6 + i * 0.15), 13 + py * (0.6 + i * 0.12) + rise
        c.shaded_ellipse(cx, cy, r, r * 0.9, ["4", "5", "6", "7", "8"], light=(-0.6, -0.8))
    if i == 0:
        c.ellipse(12, 13, 3, 3, "9")
    if i >= 3:
        c = c.dissolve([0, 0, 0, 0.25, 0.5, 0.75][i], seed=i)
    return c.outlined() if i < 3 else c


def sparkle(i):
    """Coin / pickup sparkle (16x16, 5 frames)."""
    c = Canvas(16, 16)
    size = [1, 3, 5, 3, 1][i]
    cx, cy = 8, 9 - i
    for k in range(-size, size + 1):
        ch = "U" if abs(k) <= 1 else "T"
        c.set(cx + k, cy, ch)
        c.set(cx, cy + k, ch)
    c.set(cx, cy, "9")
    if i >= 2:
        c.set(cx - 5, cy + 3 - i, "T")
        c.set(cx + 5, cy + 1 - i, "S")
    return c


def dust(i):
    """Footstep / landing dust (16x16, 4 frames)."""
    c = Canvas(16, 16)
    r = [1.5, 2.5, 3.0, 3.0][i]
    for px in (-3, 3):
        c.shaded_ellipse(8 + px * (1 + i * 0.3), 11 - i * 0.5, r, r * 0.8, ["4", "5", "6", "7"])
    if i == 3:
        c = c.dissolve(0.5, seed=2)
    return c
