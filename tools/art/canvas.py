"""Tiny palette-indexed pixel canvas used to author every Dungeonbound sprite.

A Canvas stores palette characters (see palette.py) in a numpy array. All
drawing is done on integer pixels, so the output never contains anti-aliasing
or colours outside the master palette.
"""
import math
import random

import numpy as np
from PIL import Image

from palette import INDEX, CHARS, RGBA_TABLE, TRANSPARENT, OUTLINE, shift

_T = INDEX[TRANSPARENT]
_O = INDEX[OUTLINE]

# 4x4 Bayer matrix for ordered dithering (values 0..15)
BAYER4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


class Canvas:
    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.a = np.full((h, w), _T, dtype=np.uint8)

    # ------------------------------------------------------------------ basics
    @staticmethod
    def from_ascii(rows):
        rows = [r for r in rows]
        h = len(rows)
        w = max(len(r) for r in rows)
        c = Canvas(w, h)
        for y, r in enumerate(rows):
            assert len(r) == w, f"row {y} has width {len(r)}, expected {w}: {r!r}"
            for x, ch in enumerate(r):
                if ch == " ":
                    ch = TRANSPARENT
                c.a[y, x] = INDEX[ch]
        return c

    def copy(self):
        c = Canvas(self.w, self.h)
        c.a = self.a.copy()
        return c

    def inside(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def get(self, x, y):
        if not self.inside(x, y):
            return TRANSPARENT
        return CHARS[self.a[y, x]]

    def set(self, x, y, ch):
        x, y = int(x), int(y)
        if self.inside(x, y):
            self.a[y, x] = INDEX[ch]

    def opaque(self, x, y):
        return self.inside(x, y) and self.a[y, x] != _T

    def rect(self, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, ch)

    def hline(self, x0, x1, y, ch):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.set(x, y, ch)

    def vline(self, x, y0, y1, ch):
        for y in range(min(y0, y1), max(y0, y1) + 1):
            self.set(x, y, ch)

    def line(self, x0, y0, x1, y1, ch):
        """Bresenham line (pixel perfect, no AA)."""
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.set(x0, y0, ch)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def line_points(self, x0, y0, x1, y1):
        pts = []
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            pts.append((x0, y0))
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy
        return pts

    def ellipse(self, cx, cy, rx, ry, ch):
        """Filled ellipse; cx/cy may be half-integers for even sizes."""
        for y in range(int(math.floor(cy - ry)) - 1, int(math.ceil(cy + ry)) + 2):
            for x in range(int(math.floor(cx - rx)) - 1, int(math.ceil(cx + rx)) + 2):
                if rx <= 0 or ry <= 0:
                    continue
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.set(x, y, ch)

    def shaded_ellipse(self, cx, cy, rx, ry, ramp_chars, light=(-0.55, -0.65), bands=None,
                       dither=False):
        """Ellipse shaded as a sphere lit from `light` (normalised x/y)."""
        n = len(ramp_chars)
        lx, ly = light
        for y in range(int(math.floor(cy - ry)) - 1, int(math.ceil(cy + ry)) + 2):
            for x in range(int(math.floor(cx - rx)) - 1, int(math.ceil(cx + rx)) + 2):
                if rx <= 0 or ry <= 0:
                    continue
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                d = nx * nx + ny * ny
                if d > 1.0:
                    continue
                nz = math.sqrt(max(0.0, 1.0 - d))
                lum = (-(nx * lx) - (ny * ly) + nz * 0.8) / 1.6 + 0.35
                lum = max(0.0, min(0.999, lum))
                f = lum * n
                if dither:
                    f += (BAYER4[y % 4][x % 4] / 16.0 - 0.5) * 0.6
                i = int(max(0, min(n - 1, math.floor(f))))
                self.set(x, y, ramp_chars[i])

    def blit(self, other, x, y, flip_h=False, only_on=None):
        src = other.a[:, ::-1] if flip_h else other.a
        for yy in range(other.h):
            for xx in range(other.w):
                v = src[yy, xx]
                if v == _T:
                    continue
                tx, ty = x + xx, y + yy
                if not self.inside(tx, ty):
                    continue
                if only_on is not None and self.a[ty, tx] == _T:
                    continue
                self.a[ty, tx] = v

    # --------------------------------------------------------------- transforms
    def flipped_h(self):
        c = self.copy()
        c.a = c.a[:, ::-1].copy()
        return c

    def flipped_v(self):
        c = self.copy()
        c.a = c.a[::-1, :].copy()
        return c

    def rotated90(self, k=1):
        """Rotate counter-clockwise by k*90 degrees (pixel exact)."""
        c = Canvas(self.w, self.h) if k % 2 == 0 else Canvas(self.h, self.w)
        c.a = np.rot90(self.a, k).copy()
        return c

    def translated(self, dx, dy):
        c = Canvas(self.w, self.h)
        c.blit(self, dx, dy)
        return c

    def mapped(self, fn):
        """Return a copy with fn(char)->char applied to every opaque pixel."""
        c = self.copy()
        for y in range(self.h):
            for x in range(self.w):
                v = self.a[y, x]
                if v == _T:
                    continue
                c.a[y, x] = INDEX[fn(CHARS[v])]
        return c

    def shaded(self, steps):
        return self.mapped(lambda ch: shift(ch, steps))

    def recolored(self, table):
        return self.mapped(lambda ch: table.get(ch, ch))

    def silhouette(self, ch, keep_outline=True):
        return self.mapped(lambda c: c if (keep_outline and c == OUTLINE) else ch)

    def outlined(self, ch=OUTLINE, diagonal=False):
        """Add a 1px outline around every opaque pixel (consistent outlines)."""
        c = self.copy()
        opaque = self.a != _T
        h, w = opaque.shape
        dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        if diagonal:
            dirs += [(1, 1), (1, -1), (-1, 1), (-1, -1)]
        for y in range(h):
            for x in range(w):
                if opaque[y, x]:
                    continue
                for dx, dy in dirs:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and opaque[ny, nx]:
                        c.a[y, x] = INDEX[ch]
                        break
        return c

    def bbox(self):
        ys, xs = np.nonzero(self.a != _T)
        if len(xs) == 0:
            return None
        return xs.min(), ys.min(), xs.max(), ys.max()

    def dissolve(self, amount, seed=0):
        """Remove a fraction of pixels in a stable ordered-dither pattern."""
        c = self.copy()
        for y in range(self.h):
            for x in range(self.w):
                if BAYER4[y % 4][(x + seed) % 4] / 16.0 < amount:
                    c.a[y, x] = _T
        return c

    # -------------------------------------------------------------------- output
    def to_image(self, scale=1):
        h, w = self.a.shape
        table = np.array(RGBA_TABLE, dtype=np.uint8)
        img = Image.fromarray(table[self.a], "RGBA")
        if scale != 1:
            img = img.resize((w * scale, h * scale), Image.NEAREST)
        return img

    def save(self, path, scale=1):
        self.to_image(scale).save(path)


class Sheet:
    """A grid of equally sized animation frames on a transparent background."""

    def __init__(self, cell_w, cell_h, cols, rows):
        self.cw, self.ch, self.cols, self.rows = cell_w, cell_h, cols, rows
        self.canvas = Canvas(cell_w * cols, cell_h * rows)

    def put(self, frame, col, row):
        assert frame.w == self.cw and frame.h == self.ch, (
            f"frame {frame.w}x{frame.h} != cell {self.cw}x{self.ch}")
        assert 0 <= col < self.cols and 0 <= row < self.rows
        self.canvas.blit(frame, col * self.cw, row * self.ch)

    def save(self, path):
        self.canvas.save(path)


def rng(seed):
    return random.Random(seed)
