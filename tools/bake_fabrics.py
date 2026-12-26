#!/usr/bin/env python3
"""Paints assets/fabrics/weaves.png and assets/fabrics/emblems.png, the texture arrays that
shaders/anime_toon.gdshader lays over clothes, armour and hair.

weaves.png   16 slices of 256 px, one under the other, in the order of Sculpt.WEAVES.
             R tone (0.5 leaves the paint alone)   G metal trim   B dark stitching and seams
emblems.png  25 slices of 128 px, in the order of Sculpt.EMBLEMS. R the badge, G its outline.
Every weave tiles sideways. The bottom edge of a slice is the hem of the garment.
Needs numpy and pillow: pip install numpy pillow
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "fabrics"
SIZE = 256
FINE = 2
n = SIZE * FINE
# u runs round the garment, v up from the hem; both 0 to 1.
U, V = np.meshgrid((np.arange(n) + 0.5) / n, 1.0 - (np.arange(n) + 0.5) / n)
TAU = math.tau
rng = np.random.default_rng(7)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def line(x, at, width, soft=0.004):
    return 1.0 - step(width * 0.5, width * 0.5 + soft, np.abs(x - at))


def noise(cx, cy, seed):
    """Smooth value noise that tiles both ways."""
    grid = np.random.default_rng(seed).random((cy, cx))
    x, y = U * cx, V * cy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = step(0, 1, x - x0), step(0, 1, y - y0)
    g = lambda a, b: grid[b % cy, a % cx]
    return (g(x0, y0) * (1 - fx) + g(x0 + 1, y0) * fx) * (1 - fy) + (g(x0, y0 + 1) * (1 - fx) + g(x0 + 1, y0 + 1) * fx) * fy


def threads(amount=0.035):
    return amount * np.sin(U * TAU * 64) * np.sin(V * TAU * 64)


def creases(amount=0.07):
    """Long soft folds that lean slightly, as cloth hangs."""
    a = noise(6, 2, 3) * 0.6 + noise(13, 3, 4) * 0.4
    return amount * (step(0.35, 0.75, a) - 0.5) * 2


def blank():
    return np.full_like(U, 0.5), np.zeros_like(U), np.zeros_like(U)


def stitch(x, at, along, count, width=0.007):
    return line(x, at, width) * (step(0.20, 0.32, np.mod(along * count, 1.0)) * (1 - step(0.68, 0.80, np.mod(along * count, 1.0))))


def leaf(cx, cy, turn, long, wide):
    """A pointed leaf; the tile wraps sideways."""
    dx = np.mod(U - cx + 0.5, 1.0) - 0.5
    dy = V - cy
    a = dx * math.cos(turn) + dy * math.sin(turn)
    b = -dx * math.sin(turn) + dy * math.cos(turn)
    t = np.clip(a / long, 0, 1)
    return (1 - step(0.0, 0.006, np.abs(b) - wide * np.sin(t * math.pi) ** 0.8)) * (a > 0) * (a < long)


def border(low, high, repeats=4):
    """Two lines with a running vine between them."""
    mid, tall = (low + high) / 2, high - low
    g = np.maximum(line(V, low, 0.014), line(V, high, 0.014))
    g = np.maximum(g, line(V, mid + tall * 0.22 * np.sin(U * TAU * repeats), 0.011))
    for i in range(repeats * 2):
        cx = (i + 0.5) / (repeats * 2)
        up = 1 if i % 2 else -1
        g = np.maximum(g, leaf(cx, mid + up * tall * 0.02, up * 0.9, 0.07, 0.013))
        g = np.maximum(g, leaf(cx, mid + up * tall * 0.02, math.pi - up * 0.9, 0.05, 0.011))
    return g


def weave():
    r, g, b = blank()
    r += threads() + creases()
    b = np.maximum(b, 0.55 * line(U, 0.5, 0.006) * 1.0)
    b = np.maximum(b, 0.4 * stitch(U, 0.525, V, 18))
    return r, g, b


def hem():
    r, g, b = blank()
    r += threads() + creases(0.09)
    # Cloth darkens towards the ground, and the band below the vine is a second, deeper dye.
    r -= 0.10 * (1 - step(0.0, 0.7, V))
    r -= 0.12 * (1 - step(0.045, 0.052, V))
    g = border(0.075, 0.235)
    g = np.maximum(g, line(V, 0.012, 0.022))
    b = np.maximum(b, 0.35 * stitch(V, 0.275, U, 24))
    return r, g, b


def brocade():
    r, g, b = blank()
    r += threads(0.03) + creases(0.05)
    for ox, oy in ((0.25, 0.32), (0.75, 0.32), (0.0, 0.62), (0.5, 0.62), (0.25, 0.92), (0.75, 0.92), (0.0, 1.22), (0.5, 1.22)):
        m = np.zeros_like(U)
        for k in range(8):
            a = k * TAU / 8
            m = np.maximum(m, leaf(ox, oy - 0.04, a, 0.105 if k % 2 == 0 else 0.07, 0.018))
        r += 0.10 * m
        dx = np.mod(U - ox + 0.5, 1.0) - 0.5
        g = np.maximum(g, 0.85 * (1 - step(0.012, 0.018, np.hypot(dx, V - oy + 0.04))))
        ring = np.abs(np.abs(dx) / 0.25 + np.abs(V - oy + 0.04) / 0.30 - 1.0)
        r += 0.06 * (1 - step(0.02, 0.05, ring))
    g = np.maximum(g, border(0.05, 0.17, 5))
    return r, g, b


def leather():
    r, g, b = blank()
    cells = noise(40, 40, 11) * 0.5 + noise(23, 23, 12) * 0.5
    r += 0.09 * (cells - 0.5) + 0.05 * (noise(5, 3, 13) - 0.5)
    r += 0.10 * line(V, 0.90, 0.02, 0.03) + 0.10 * line(V, 0.12, 0.02, 0.03)
    b = np.maximum(b, 0.7 * stitch(V, 0.07, U, 20, 0.010))
    b = np.maximum(b, 0.7 * stitch(V, 0.95, U, 20, 0.010))
    b = np.maximum(b, 0.6 * line(U, 0.5, 0.007))
    return r, g, b


def plate():
    r, g, b = blank()
    r += 0.05 * (noise(3, 40, 21) - 0.5)
    # A raised rim, then an engraved scroll.
    r += 0.16 * line(V, 0.09, 0.02, 0.01) + 0.10 * line(V, 0.93, 0.02, 0.01)
    b = np.maximum(b, 0.6 * line(V, 0.125, 0.010) + 0.5 * line(V, 0.895, 0.010))
    g = np.maximum(line(V, 0.035, 0.05), line(V, 0.975, 0.035))
    for k in range(4):
        cx = (k + 0.5) / 4
        dx = np.mod(U - cx + 0.5, 1.0) - 0.5
        for up in (1, -1):
            rad = np.hypot(dx * 2.0, (V - 0.5) - up * 0.16)
            ang = np.arctan2((V - 0.5) - up * 0.16, dx * 2.0) * up
            spiral = np.abs(np.mod(rad * 9.0 - ang / TAU, 1.0) - 0.5)
            b = np.maximum(b, 0.55 * (1 - step(0.06, 0.12, spiral)) * (rad < 0.17))
        g = np.maximum(g, 1 - step(0.010, 0.016, np.hypot(dx, V - 0.5)))
        # Rivets along the rim.
        g = np.maximum(g, 1 - step(0.011, 0.016, np.hypot(np.mod(U - cx - 0.125 + 0.5, 1.0) - 0.5, V - 0.165)))
    return r, g, b


def knit():
    r, g, b = blank()
    ribs = np.abs(np.mod(U * 16, 1.0) - 0.5) * 2
    chev = np.mod(V * 26 + ribs * 0.9, 1.0)
    r += 0.13 * (0.5 - ribs) + 0.07 * (chev - 0.5)
    b = 0.35 * (ribs > 0.92)
    return r, g, b


def pleat():
    r, g, b = blank()
    fold = np.mod(U * 4, 1.0)
    r += 0.13 * (step(0.0, 0.85, fold) - 0.55) + threads(0.03)
    b = np.maximum(b, 0.65 * line(fold, 0.985, 0.03, 0.02))
    g = np.maximum(line(V, 0.085, 0.022), line(V, 0.135, 0.009))
    r -= 0.13 * (1 - step(0.055, 0.062, V))
    # A quiet plaid.
    r += 0.06 * line(np.mod(U * 4, 1.0), 0.45, 0.05, 0.01) + 0.06 * line(np.mod(V * 3, 1.0), 0.5, 0.05, 0.01)
    return r, g, b


def lace():
    r, g, b = blank()
    r += 0.05 + threads(0.03)
    for k in range(8):
        cx = (k + 0.5) / 8
        d = np.hypot(np.mod(U - cx + 0.5, 1.0) - 0.5, V - 0.075)
        b = np.maximum(b, 0.30 * line(d, 0.050, 0.010) + 0.42 * (d < 0.016))
        d2 = np.hypot(np.mod(U - cx - 0.0625 + 0.5, 1.0) - 0.5, V - 0.20)
        b = np.maximum(b, 0.34 * (d2 < 0.014) + 0.22 * line(d2, 0.030, 0.007))
    b = np.maximum(b, 0.30 * line(V, 0.265, 0.008))
    r += creases(0.05)
    return r, g, b


def scales():
    r, g, b = blank()
    rows = 8
    row = np.floor(V * rows)
    x = np.mod(U * 8 + 0.5 * np.mod(row, 2), 1.0) - 0.5
    y = np.mod(V * rows, 1.0)
    d = np.hypot(x * 1.15, y - 0.72)
    r += 0.16 * (y - 0.5) + 0.05 * (np.abs(x) < 0.05)
    b = 0.75 * line(d, 0.66, 0.08, 0.05) * (y < 0.75)
    g = 1 - step(0.05, 0.08, np.hypot(x, y - 0.30))
    return r, g, b


def fur():
    r, g, b = blank()
    lean = U * 34 + 0.55 * np.sin(V * TAU * 2) + 2.0 * noise(8, 5, 31)
    strand = np.abs(np.mod(lean, 1.0) - 0.5) * 2
    r += 0.18 * (strand - 0.5) * (0.6 + 0.8 * noise(20, 6, 32))
    b = 0.35 * (strand < 0.10) * noise(26, 9, 33)
    return r, g, b


def hair():
    r, g, b = blank()
    lean = U + 0.012 * np.sin(V * TAU)
    fine = np.zeros_like(U)
    for count, weight, seed in ((12, 0.5, 41), (29, 0.32, 42), (61, 0.18, 43)):
        table = np.random.default_rng(seed).random(count)
        x = np.mod(lean, 1.0) * count
        i = np.floor(x).astype(int)
        f = step(0, 1, x - i)
        fine += weight * (table[i % count] * (1 - f) + table[(i + 1) % count] * f)
    r += 0.30 * (fine - 0.5)
    b = 0.45 * step(0.62, 0.80, 1 - fine) * (0.35 + 0.65 * step(0.0, 0.5, V))
    # Light gathers near the tips.
    g = 0.0 * U
    return r, g, b


def quilt():
    r, g, b = blank()
    a = np.abs(np.mod(U * 6 + V * 6, 1.0) - 0.5) * 2
    c = np.abs(np.mod(U * 6 - V * 6, 1.0) - 0.5) * 2
    r += 0.12 * (1 - np.maximum(a, c)) - 0.03 + threads(0.02)
    b = 0.6 * step(0.90, 0.97, np.maximum(a, c))
    g = (step(0.93, 0.97, a) * step(0.93, 0.97, c))
    return r, g, b


def clockwork():
    r, g, b = blank()
    r += 0.04 * (noise(30, 30, 51) - 0.5)
    for cx, cy, rad, teeth in ((0.28, 0.62, 0.20, 14), (0.74, 0.36, 0.15, 11), (0.80, 0.82, 0.10, 8)):
        dx = np.mod(U - cx + 0.5, 1.0) - 0.5
        dy = V - cy
        d, a = np.hypot(dx, dy), np.arctan2(dy, dx)
        edge = rad + 0.018 * (np.sin(a * teeth) > 0)
        r += 0.09 * (d < edge) - 0.09 * (d < rad * 0.45)
        b = np.maximum(b, 0.6 * line(d, edge, 0.010) + 0.5 * line(d, rad * 0.45, 0.010))
        g = np.maximum(g, (d < rad * 0.16) * 1.0)
    for y in (0.06, 0.96):
        g = np.maximum(g, line(V, y, 0.03))
    b = np.maximum(b, 0.5 * line(V, 0.10, 0.008))
    return r, g, b


def stripe():
    """Sleeves and trousers: a piped seam down the outside."""
    r, g, b = blank()
    r += threads() + creases(0.09)
    g = np.maximum(line(U, 0.25, 0.022), line(V, 0.05, 0.020))
    b = np.maximum(b, 0.45 * line(U, 0.287, 0.006) + 0.45 * line(U, 0.213, 0.006))
    b = np.maximum(b, 0.35 * stitch(V, 0.09, U, 20))
    return r, g, b


def boot():
    r, g, b = blank()
    r += 0.08 * (noise(34, 34, 61) * 0.6 + noise(9, 7, 62) * 0.4 - 0.5)
    # Creases where the ankle bends.
    for y, w in ((0.13, 0.04), (0.19, 0.03), (0.25, 0.03)):
        r += 0.08 * line(V + 0.02 * np.sin(U * TAU * 2), y, w * 0.4, 0.02) - 0.05 * line(V + 0.02 * np.sin(U * TAU * 2), y - 0.022, w * 0.4, 0.02)
    b = np.maximum(b, 0.6 * line(U, 0.5, 0.008) + 0.5 * stitch(U, 0.53, V, 22) + 0.5 * stitch(U, 0.47, V, 22))
    g = line(V, 0.965, 0.045)
    b = np.maximum(b, 0.6 * stitch(V, 0.915, U, 22))
    return r, g, b


WEAVES = [blank, weave, hem, brocade, leather, plate, knit, pleat, lace, scales, fur, hair, quilt, clockwork, stripe, boot]


# --- Emblems -----------------------------------------------------------------------

E = 128
F = 6


class Badge:
    """A tiny drawing board from -1 to 1, y up."""

    def __init__(self):
        self.image = Image.new("L", (E * F, E * F), 0)
        self.pen = ImageDraw.Draw(self.image)

    def _p(self, points):
        k = E * F / 2
        return [(k + x * k * 0.86, k - y * k * 0.86) for x, y in points]

    def poly(self, points, fill=255):
        self.pen.polygon(self._p(points), fill=fill)
        return self

    def disc(self, x, y, r, fill=255, ry=None):
        ry = r if ry is None else ry
        a, b = self._p([(x - r, y + ry), (x + r, y - ry)])
        self.pen.ellipse([a, b], fill=fill)
        return self

    def ring(self, x, y, r, width, ry=None):
        ry = r if ry is None else ry
        return self.disc(x, y, r, 255, ry).disc(x, y, r - width, 0, ry - width)

    def bar(self, points, width, fill=255):
        px = self._p(points)
        w = int(width * E * F / 2 * 0.86)
        self.pen.line(px, fill=fill, width=w, joint="curve")
        for x, y in (px[0], px[-1]):
            self.pen.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=fill)
        return self

    def star(self, x, y, points, outer, inner, turn=0.0, fill=255):
        return self.poly([(x + math.sin(turn + i * math.pi / points) * (outer if i % 2 == 0 else inner), y + math.cos(turn + i * math.pi / points) * (outer if i % 2 == 0 else inner)) for i in range(points * 2)], fill)


def arc(x, y, r, a, b, count=24):
    return [(x + math.sin(math.radians(a + (b - a) * i / count)) * r, y + math.cos(math.radians(a + (b - a) * i / count)) * r) for i in range(count + 1)]


def mirrored(points):
    return points + [(-x, y) for x, y in reversed(points)]


def emblems():
    b = Badge
    yield b().poly(mirrored([(0, 0.95), (0.22, 0.45), (0.52, 0.05), (0.46, -0.45), (0.2, -0.72)])).poly(mirrored([(0, 0.2), (0.2, -0.15), (0.16, -0.45)]), 0).bar([(-0.5, -0.9), (0.5, -0.9)], 0.12)  # wickfolk
    yield b().disc(-0.05, 0.05, 0.9).disc(0.28, 0.24, 0.72, 0).poly([(-0.2, 0.62), (0.02, 0.5), (0.5, -0.7)]).poly([(0.12, 0.72), (0.36, 0.6), (0.72, -0.5)]).poly([(-0.46, 0.4), (-0.26, 0.32), (0.18, -0.8)])  # crimson woods
    g = b().star(0, 0, 10, 0.95, 0.74, 0.15).disc(0, 0, 0.74).disc(0, 0, 0.52, 0).disc(0, 0.12, 0.22).poly([(-0.10, 0.1), (0.10, 0.1), (0.18, -0.42), (-0.18, -0.42)])
    yield g  # clockwork syndicate
    f = b()
    for k in range(6):
        a = k * math.pi / 3
        d = lambda r, s: (math.sin(a) * r + math.cos(a) * s, math.cos(a) * r - math.sin(a) * s)
        f.bar([(0, 0), d(0.92, 0)], 0.11).bar([d(0.45, 0), d(0.72, 0.24)], 0.09).bar([d(0.45, 0), d(0.72, -0.24)], 0.09)
    yield f  # frozen court
    yield b().poly([(0, 0.98), (0.4, 0.3), (0, -0.98), (-0.4, 0.3)]).poly([(0, 0.7), (0.05, 0.25), (0, -0.6), (-0.05, 0.25)], 0).poly([(0.5, 0.55), (0.82, 0.12), (0.42, -0.42)]).poly([(-0.5, 0.55), (-0.82, 0.12), (-0.42, -0.42)])  # glass order
    yield b().ring(0, 0, 0.95, 0.13).bar([(-0.62, 0.34), (0.62, 0.34)], 0.15).bar([(-0.46, 0.06), (0.46, 0.06)], 0.10).bar([(-0.36, 0.34), (-0.36, -0.62)], 0.14).bar([(0.36, 0.34), (0.36, -0.62)], 0.14)  # jade gate
    yield b().ring(0, 0, 0.72, 0.09).star(0, 0, 4, 0.98, 0.20).star(0, 0, 4, 0.52, 0.16, math.pi / 4).disc(0, 0, 0.10, 0)  # wanderers
    yield b().poly([(0, 0.92), (0.88, -0.62), (-0.88, -0.62)]).poly([(0, 0.58), (0.60, -0.46), (-0.60, -0.46)], 0).disc(0, -0.16, 0.30, 255, 0.18).disc(0, -0.16, 0.11, 0).bar([(-0.7, -0.88), (0.7, -0.88)], 0.10)  # witch hunt
    yield b().poly([(-0.34, 0.45), (0.34, 0.45), (0.44, -0.75), (-0.44, -0.75)]).poly([(-0.46, 0.92), (-0.46, 0.45), (0.46, 0.45), (0.46, 0.92), (0.24, 0.92), (0.24, 0.7), (0.11, 0.7), (0.11, 0.92), (-0.11, 0.92), (-0.11, 0.7), (-0.24, 0.7), (-0.24, 0.92)]).poly([(-0.10, 0.02), (0, 0.2), (0.10, 0.02), (0.10, -0.24), (-0.10, -0.24)], 0).bar([(-0.72, -0.86), (0.72, -0.86)], 0.13)  # tower wardens
    yield b().poly([(-0.22, 0.2), (0.22, 0.2), (0.22, -0.8), (-0.22, -0.8)]).poly(mirrored([(0, 0.95), (0.16, 0.6), (0, 0.32)])).bar([(-0.5, -0.86), (0.5, -0.86)], 0.13).bar([(0.22, 0.05), (0.36, -0.2)], 0.12)  # tallow
    yield b().bar([(-0.7, -0.7), (0.7, 0.7)], 0.15).bar([(-0.7, 0.7), (0.7, -0.7)], 0.15).bar([(-0.62, 0.3), (-0.3, 0.62)], 0.09).bar([(0.62, 0.3), (0.3, 0.62)], 0.09).bar([(-0.62, -0.3), (-0.3, -0.62)], 0.09).bar([(0.62, -0.3), (0.3, -0.62)], 0.09)  # grafters
    yield b().ring(0, 0.72, 0.22, 0.10).bar([(0, 0.5), (0, -0.8)], 0.14).bar([(-0.4, 0.3), (0.4, 0.3)], 0.12).bar(arc(0, -0.12, 0.70, 105, 255), 0.14)  # drowned
    yield b().poly([(0, 0.9), (0.85, -0.7), (0.02, -0.35)]).poly([(-0.06, 0.8), (-0.85, -0.7), (-0.06, -0.35)])  # folded court
    yield b().poly([(math.sin(k * math.pi / 3) * 0.95, math.cos(k * math.pi / 3) * 0.95) for k in range(6)]).poly([(math.sin(k * math.pi / 3) * 0.78, math.cos(k * math.pi / 3) * 0.78) for k in range(6)], 0).star(0, 0, 3, 0.62, 0.24)  # glass swarm
    yield b().poly(mirrored([(0, 0.2), (0.3, 0.72), (0.95, 0.62), (0.7, -0.05), (0.12, -0.12)])).poly(mirrored([(0, -0.15), (0.55, -0.2), (0.42, -0.78), (0.08, -0.4)])).disc(0.52, 0.36, 0.13, 0).disc(-0.52, 0.36, 0.13, 0).bar([(0, 0.4), (0, -0.7)], 0.10)  # moth choir
    yield b().disc(0, 0.38, 0.52).bar([(0, 0.2), (0, -0.4)], 0.18).bar([(0, -0.35), (-0.5, -0.86)], 0.11).bar([(0, -0.35), (0.5, -0.86)], 0.11).bar([(0, -0.3), (0, -0.9)], 0.11).disc(0, 0.38, 0.16, 0)  # peat barony
    yield b().poly([(0, 0.95), (0.55, 0.3), (0, -0.45), (-0.55, 0.3)]).bar([(0, 0.9), (0, -0.4)], 0.05, 0).bar([(-0.5, 0.3), (0.5, 0.3)], 0.05, 0).bar([(0, -0.45), (0.2, -0.62), (-0.12, -0.78), (0.12, -0.95)], 0.08)  # kite regiment
    yield b().poly([(-0.72, 0.85), (0.5, 0.85), (0.72, 0.62), (0.72, 0.34), (-0.72, 0.34)]).bar([(0, 0.4), (0, -0.9)], 0.17)  # slag union
    yield b().bar([(-0.75, 0.66), (0.75, 0.66)], 0.20).bar([(-0.75, 0.22), (0.35, 0.22)], 0.20).bar([(-0.4, -0.22), (0.75, -0.22)], 0.20).bar([(-0.75, -0.66), (0.5, -0.66)], 0.20)  # redaction office
    yield b().poly(arc(0, 0.02, 0.85, -90, 90)).poly([(-0.2, 0.05), (0.2, 0.05), (0.28, -0.85), (-0.28, -0.85)]).disc(-0.35, 0.36, 0.13, 0).disc(0.26, 0.5, 0.11, 0).disc(0.48, 0.2, 0.08, 0)  # fungal
    yield b().poly([(0.22, 0.98), (-0.52, -0.10), (-0.06, -0.10), (-0.24, -0.98), (0.52, 0.18), (0.06, 0.18)])  # thunder circus
    yield b().disc(0, 0.2, 0.55, 255, 0.72).disc(0, 0.2, 0.42, 0, 0.59).bar([(0, -0.55), (0, -0.92)], 0.15).bar([(-0.34, -0.24), (0.34, 0.66)], 0.09)  # unreflected
    yield b().star(0.36, 0.36, 5, 0.58, 0.26, 0.3).bar([(0.1, 0.12), (-0.85, -0.55)], 0.10).bar([(0.25, 0.0), (-0.55, -0.85)], 0.10).bar([(0.0, 0.3), (-0.92, -0.18)], 0.08)  # comet fleet
    yield b().poly([(-0.8, 0.55), (-0.4, 0.1), (0, 0.85), (0.4, 0.1), (0.8, 0.55), (0.62, -0.5), (-0.62, -0.5)]).bar([(-0.6, -0.72), (0.6, -0.72)], 0.14).disc(0, -0.16, 0.13, 0)  # wax court
    yield b().star(0, 0, 12, 0.98, 0.66).disc(0, 0, 0.62, 0).disc(0.05, 0.03, 0.5)  # eclipse


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    slices = []
    for make in WEAVES:
        r, g, b = make()
        block = np.stack([np.clip(c, 0, 1) for c in (r, g, b)], axis=-1)
        block = block.reshape(SIZE, FINE, SIZE, FINE, 3).mean(axis=(1, 3))
        slices.append(block)
    Image.fromarray((np.concatenate(slices) * 255 + 0.5).astype(np.uint8)).save(OUT / "weaves.png", optimize=True)
    sheet = []
    for badge in emblems():
        fat = badge.image.filter(ImageFilter.MaxFilter(3))
        for _ in range(12):
            fat = fat.filter(ImageFilter.MaxFilter(3))
        a = np.asarray(badge.image.resize((E, E), Image.LANCZOS))
        rim = np.asarray(fat.resize((E, E), Image.LANCZOS))
        sheet.append(np.stack([a, np.maximum(rim, a), np.zeros_like(a)], axis=-1))
    Image.fromarray(np.concatenate(sheet)).save(OUT / "emblems.png", optimize=True)
    print(len(slices), "weaves,", len(sheet), "emblems")


if __name__ == "__main__":
    main()
