"""Slime enemy: a shaded blob built from ellipses so squash & stretch stays
pixel-clean. 24x24 frames, anchor (12, 21) = bottom centre of the blob."""
from canvas import Canvas
from palette import ramp

GREEN = ramp("slime")                       # V W X Y Z
CRIMSON = ["F", "G", "H", "I", "J"]
BASE_Y = 21


def blob(rx, ry, dy=0, colours=GREEN, eyes=True, look=0):
    """rx/ry = radii, dy = vertical hop offset (negative = up)."""
    c = Canvas(24, 24)
    cx = 12.0
    bottom = BASE_Y + 1 + dy
    cy = bottom - ry
    # body: shaded sphere, flattened bottom 2px
    c.shaded_ellipse(cx, cy, rx, ry, colours, light=(-0.5, -0.75))
    for y in range(int(bottom), 24):
        for x in range(24):
            c.set(x, y, ".")
    # dark rim along the ground contact
    for x in range(24):
        y = int(bottom) - 1
        if c.opaque(x, y) and not c.opaque(x, y + 1):
            c.set(x, y, colours[0] if c.get(x, y) in colours[:2] else colours[1])
    # specular highlight
    hx, hy = int(cx - rx * 0.45), int(cy - ry * 0.5)
    c.set(hx, hy, "9")
    c.set(hx + 1, hy, colours[4])
    c.set(hx, hy + 1, colours[4])
    if eyes:
        ey = int(cy + ry * 0.1)
        for ex in (int(cx - 3 + look), int(cx + 2 + look)):
            c.set(ex, ey, "0")
            c.set(ex, ey - 1, "0")
            c.set(ex + 0 if ex < cx else ex, ey - 1, "0")
        c.set(int(cx - 3 + look), ey - 1, "9")
        c.set(int(cx + 2 + look), ey - 1, "9")
    return c


def idle(colours):
    shapes = [(7.0, 5.5), (7.5, 5.0), (7.0, 5.5), (6.5, 6.0)]
    return [blob(rx, ry, 0, colours).outlined() for rx, ry in shapes]


def move(colours):
    # squash, stretch, rise, apex, fall, land
    shapes = [(8.0, 4.5, 0), (6.0, 7.0, -1), (6.5, 6.0, -4), (7.0, 5.5, -6),
              (6.5, 6.5, -3), (8.5, 4.0, 0)]
    return [blob(rx, ry, dy, colours).outlined() for rx, ry, dy in shapes]


def hurt(colours):
    flash = blob(8.0, 4.5, 0, colours).silhouette("9").outlined()
    squish = blob(8.5, 4.0, 0, colours, look=0).outlined()
    return [flash, squish]


def death(colours):
    frames = [blob(8.0, 4.5, 0, colours).silhouette("9").outlined()]
    for i, (rx, ry) in enumerate([(9.0, 3.5), (10.0, 2.5), (10.5, 2.0), (10.5, 2.0), (10.5, 1.5)]):
        f = blob(rx, ry, 0, colours, eyes=i < 1)
        # droplets flying off
        if i < 3:
            for (px, py) in [(-9 - i, -3 - i), (9 + i, -4 - i), (-4, -6 - i * 2), (5, -7 - i * 2)]:
                f.set(12 + px, BASE_Y + py, colours[3])
        if i >= 2:
            f = f.dissolve([0, 0, 0.25, 0.5, 0.75][i], seed=i)
        frames.append(f.outlined() if i < 2 else f)
    return frames
