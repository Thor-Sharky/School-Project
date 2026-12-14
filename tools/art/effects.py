"""Effects: shadows, sword slashes, hit sparks, smoke, sparkles, light textures."""
import math

from canvas import Canvas, BAYER4


def shadow(w=12, h=5):
    c = Canvas(16, 8)
    c.ellipse(8, 4, w / 2, h / 2, "1")
    return c
