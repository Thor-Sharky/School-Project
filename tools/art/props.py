"""Props and interactive objects (training dummy, barrels, crates, ...)."""
from canvas import Canvas

DUMMY = Canvas.from_ascii([
    "................",
    "................",
    "......PPN.......",
    ".....PNNNM......",
    ".....N0NN0......",
    ".....NN0NM......",
    ".....P0NN0......",
    "......NMML......",
    ".......ML.......",
    "...SSTTSSSRR....",
    "..STTSTSSRRRQ...",
    "...STTSSSSRR....",
    "....TSSKKSR.....",
    "....SSTSSSR.....",
    "....TSSSSRR.....",
    ".....SSRSR......",
    ".....RSSRR......",
    ".......ML.......",
    ".......ML.......",
    ".......ML.......",
    ".......ML.......",
    ".....LMMMLK.....",
    "....KLLLLLLK....",
    "................",
])


def _skew(c, k, base_y=21):
    """Lean the sprite: rows above base_y shift by k * height fraction."""
    out = Canvas(c.w, c.h)
    for y in range(c.h):
        dx = round(k * (base_y - y) / base_y) if y < base_y else 0
        for x in range(c.w):
            ch = c.get(x, y)
            if ch != ".":
                out.set(x + dx, y, ch)
    return out


def dummy_frames():
    """Training dummy: idle + 3-frame hit wobble. 32x32 cells, anchor (16, 28)."""
    frames = []
    for k in [0, 3, -2, 1]:
        cell = Canvas(32, 32)
        cell.blit(_skew(DUMMY, k), 8, 5)
        frames.append(cell.outlined())
    return frames
