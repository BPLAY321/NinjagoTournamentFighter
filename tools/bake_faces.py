#!/usr/bin/env python3
"""Paints assets/faces/<mood>.png, the masks that shaders/anime_face.gdshader colours in.

Every image is four 512 px tiles covering the same patch of face (see AREA):
  top left      R white of the eye   G iris           B tone (light and dark inside the eye)
  top right     R ink                G highlights     B brows
  bottom left   R skin shadow        G mouth          B blush
  bottom right  R ink of the closed eye               G its skin shadow
Needs numpy and pillow: pip install numpy pillow
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "faces"
TILE = 512
FINE = 3
# Metres around AnimeBody.HEAD_AT: left, right, bottom, top. Keep in step with AnimeBody.FACE_AREA.
AREA = (-0.150, 0.150, -0.180, 0.100)

n = TILE * FINE
X, Y = np.meshgrid(np.linspace(AREA[0], AREA[1], n), np.linspace(AREA[3], AREA[2], n))
SOFT = (AREA[1] - AREA[0]) / TILE * 0.8

MOODS = {
    #          top    bottom slant  brow tilt, brow y, brow weight, lid heavy
    "calm": dict(top=0.050, low=0.046, slant=0.02, tilt=-0.05, brow=0.046, weight=1.0, droop=0.0),
    "fierce": dict(top=0.036, low=0.040, slant=0.24, tilt=0.44, brow=0.030, weight=1.45, droop=0.0),
    "sleepy": dict(top=0.026, low=0.040, slant=-0.12, tilt=-0.20, brow=0.044, weight=0.9, droop=0.5),
    "smug": dict(top=0.034, low=0.041, slant=0.16, tilt=0.20, brow=0.042, weight=1.1, droop=0.2),
}
EYE = (0.0735, -0.040)
HALF = 0.044


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def inside(d, soft=SOFT):
    """Coverage of a signed distance: 1 where d < 0."""
    return 1.0 - step(-soft, soft, d)


def ellipse(x, y, cx, cy, rx, ry):
    r = np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
    return (r - 1.0) * min(rx, ry)


def stroke(x, y, points, widths):
    """Distance to a tapering polyline."""
    best = np.full_like(x, 9.0)
    for (ax, ay), (bx, by), wa, wb in zip(points, points[1:], widths, widths[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-12), 0, 1)
        d = np.hypot(x - ax - dx * t, y - ay - dy * t) - (wa + (wb - wa) * t)
        best = np.minimum(best, d)
    return best


def curve(points, count=28):
    """Catmull-Rom through a few points."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    parts = len(p) - 3
    for k in range(count + 1):
        t = k / count * parts
        i = min(int(t), parts - 1)
        t -= i
        a, b, c, d = p[i : i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    return [tuple(q) for q in out]


def paint(name, m):
    tiles = np.zeros((2, 2, n, n, 3))
    white, iris, tone = (np.zeros_like(X) for _ in range(3))
    ink, shine, brow = (np.zeros_like(X) for _ in range(3))
    shade, mouth, blush = (np.zeros_like(X) for _ in range(3))
    closed, closed_shade = np.zeros_like(X), np.zeros_like(X)
    for side in (1.0, -1.0):
        # x runs outwards from the nose on both sides; `lit` runs the same way on both.
        x = X * side
        u = (x - EYE[0]) / HALF
        lid = EYE[1] + m["slant"] * (x - EYE[0])
        round_top = np.clip(1 - np.abs(u) ** 2.3, 0, 1) ** 0.62
        round_low = np.clip(1 - np.abs(u * 1.04) ** 2.6, 0, 1) ** 0.70
        flat = np.clip(1 - m["droop"] * 0.55 * round_top**2, 0, 1)
        top = lid + m["top"] * round_top * flat
        low = lid - m["low"] * round_low
        open_eye = inside(np.maximum(Y - top, low - Y)) * (np.abs(u) < 1.0)

        white = np.maximum(white, open_eye)
        cx, cy = EYE[0] - 0.0025, EYE[1] - 0.001
        d_iris = ellipse(x, Y, cx, cy, 0.0305, 0.0440)
        in_iris = inside(d_iris) * open_eye
        iris = np.maximum(iris, in_iris)
        # Tone of the white: the upper lid throws a shadow on it.
        t = 1.0 - 0.42 * (1 - step(0.004, 0.022, top - Y))
        # Tone of the iris: dark at the top, a bright bowl at the bottom, fine spokes, a dark rim.
        r = np.sqrt(((x - cx) / 0.0305) ** 2 + ((Y - cy) / 0.0440) ** 2)
        down = (cy - Y) / 0.0440
        angle = np.arctan2(Y - cy, x - cx)
        spokes = 0.5 + 0.5 * np.sin(angle * 23 + np.sin(angle * 7) * 1.4)
        glow = 0.34 + 0.40 * step(-0.75, 0.80, down)
        glow += 0.20 * spokes * step(0.40, 0.62, r) * (1 - step(0.80, 0.92, r)) * step(-0.3, 0.6, down)
        bowl = step(0.62, 0.70, r) * (1 - step(0.80, 0.88, r)) * step(0.15, 0.55, down)
        glow += 0.30 * bowl
        glow *= 1.0 - 0.72 * step(0.86, 0.97, r)
        pupil = inside(ellipse(x, Y, cx, cy + 0.002, 0.0125, 0.0205), SOFT * 2.2)
        glow = glow * (1 - pupil) + pupil * (0.03 + 0.10 * step(0.0, 0.5, down))
        glow *= 1.0 - 0.55 * (1 - step(0.002, 0.020, top - Y))
        tone = np.where(open_eye > 0.001, np.where(in_iris > 0.5, glow, t), tone)

        # Highlights: one lamp, so the same side of both eyes.
        lx = X - side * EYE[0]
        a = np.radians(24)
        hx, hy = lx - 0.0105, Y - (cy + 0.0175 - m["droop"] * 0.012 - (0.050 - m["top"]) * 0.42)
        big = ellipse(hx * np.cos(a) + hy * np.sin(a), -hx * np.sin(a) + hy * np.cos(a), 0, 0, 0.0082, 0.0118)
        small = ellipse(lx, Y, -0.0125, cy - 0.0205, 0.0046, 0.0052)
        dot = ellipse(lx, Y, 0.0040, cy - 0.0290, 0.0024, 0.0022)
        shine = np.maximum(shine, np.maximum.reduce([inside(big), inside(small) * 0.95, inside(dot) * 0.75]) * open_eye)

        # Upper lash: thick over the middle and swept out past the corner, with a few loose lashes.
        us = np.linspace(-0.985, 0.97, 34)
        px = EYE[0] + us * HALF
        rt = np.clip(1 - np.abs(us) ** 2.3, 0, 1) ** 0.62
        py = EYE[1] + m["slant"] * (px - EYE[0]) + m["top"] * rt * np.clip(1 - m["droop"] * 0.55 * rt**2, 0, 1)
        thick = 0.0010 + 0.0048 * np.sin(np.clip((us + 1.0) / 2.15, 0, 1) * np.pi * 0.80) ** 1.1
        upper = [(a_, b_ + w * 0.55) for a_, b_, w in zip(px, py, thick)]
        d = stroke(x, Y, upper, list(thick))
        end = upper[-1]
        wing = curve([upper[-5], (end[0] + 0.0035, end[1] + 0.0030), (end[0] + 0.0125, end[1] + 0.0150)], 8)
        d = np.minimum(d, stroke(x, Y, wing, list(np.linspace(0.0046, 0.0004, len(wing)))))
        for k, (at, reach) in enumerate(((26, 0.0125), (29, 0.0135), (22, 0.0090))):
            root = upper[at]
            tip = (root[0] + reach * 0.85, root[1] + reach * 0.95)
            lash = curve([root, ((root[0] * 1.0 + tip[0]) / 2 + 0.002, (root[1] + tip[1]) / 2 - 0.0012), tip], 6)
            d = np.minimum(d, stroke(x, Y, lash, list(np.linspace(0.0030, 0.0003, len(lash)))))
        ink = np.maximum(ink, inside(d))
        # Lower lash line, only over the outer two thirds, with two small ticks.
        us = np.linspace(-0.25, 0.93, 18)
        px = EYE[0] + us * HALF
        py = EYE[1] + m["slant"] * (px - EYE[0]) - m["low"] * np.clip(1 - np.abs(us * 1.04) ** 2.6, 0, 1) ** 0.70
        lower = list(zip(px, py))
        d = stroke(x, Y, lower, list(np.linspace(0.0003, 0.0019, len(lower))))
        for at in (12, 15):
            root = lower[at]
            d = np.minimum(d, stroke(x, Y, [root, (root[0] + 0.0040, root[1] - 0.0058)], [0.0014, 0.0002]))
        ink = np.maximum(ink, inside(d) * 0.88)
        # Crease of the lid, and the hollow between it and the lashes.
        us = np.linspace(-0.62, 0.86, 16)
        px = EYE[0] + us * HALF * 1.02
        rt = np.clip(1 - np.abs(us) ** 2.3, 0, 1) ** 0.62
        py = EYE[1] + m["slant"] * (px - EYE[0]) + m["top"] * rt + 0.0165 - m["droop"] * 0.006
        crease = stroke(x, Y, list(zip(px, py)), list(0.0004 + 0.0011 * np.sin(np.linspace(0.1, 0.95, 16) * np.pi)))
        shade = np.maximum(shade, inside(crease, SOFT * 1.4) * 0.75)
        shade = np.maximum(shade, 0.16 * np.exp(-(((x - EYE[0]) / 0.040) ** 2) - ((Y - top - 0.004) / 0.011) ** 2))

        # Closed: one soft curve, the lashes pointing down.
        us = np.linspace(-0.95, 1.0, 24)
        px = EYE[0] + us * HALF
        shut = EYE[1] - 0.020 + m["slant"] * 0.5 * (px - EYE[0]) - 0.013 * np.clip(1 - us**2, 0, 1)
        line = list(zip(px, shut))
        d = stroke(x, Y, line, list(0.0009 + 0.0030 * np.sin(np.clip((us + 1) / 2.2, 0, 1) * np.pi * 0.85)))
        for at in (15, 19, 22):
            root = line[at]
            d = np.minimum(d, stroke(x, Y, [root, (root[0] + 0.0060, root[1] - 0.0065)], [0.0020, 0.0003]))
        closed = np.maximum(closed, inside(d))
        lid_y = np.interp(x, px, shut)
        closed_shade = np.maximum(closed_shade, 0.20 * np.exp(-(((x - EYE[0]) / 0.040) ** 2) - ((Y - lid_y - 0.012) / 0.014) ** 2))

        # Brow: a full brush stroke, thin at the tail.
        bx = np.linspace(-0.037, 0.045, 16)
        k = (bx - bx[0]) / (bx[-1] - bx[0])
        by = m["brow"] + bx * m["tilt"] + 0.0075 * np.sin(k * np.pi * 0.9) - 0.010 * np.clip(k - 0.62, 0, 1) ** 1.2
        wide = m["weight"] * 0.0034 * np.clip(np.sin((0.16 + k * 0.80) * np.pi), 0.06, 1) ** 0.9
        brow = np.maximum(brow, inside(stroke(x, Y, list(zip(EYE[0] + bx, by)), list(wide))))

        blush = np.maximum(blush, np.exp(-(((x - 0.098) / 0.026) ** 2) - ((Y + 0.096) / 0.013) ** 2))

    # Nose: a small wedge of shadow under the tip and a hint of the bridge on the dark side.
    tip = np.maximum(np.abs(X - 0.001) * 1.25 + (-(Y + 0.0885)) * 0.0 - 0.0085, np.abs(Y + 0.0955 + np.abs(X) * 0.25) - 0.0026)
    shade = np.maximum(shade, inside(tip, SOFT * 2.0) * 0.85)
    bridge = np.exp(-(((X + 0.0095) / 0.0040) ** 2) - ((Y + 0.068) / 0.020) ** 2)
    shade = np.maximum(shade, bridge * 0.22)
    # Mouth: one drawn line per mood, and the shadow under the lower lip.
    lines = {
        "calm": [(-0.0225, -0.1355), (-0.010, -0.1395), (0.010, -0.1395), (0.0225, -0.1355)],
        "fierce": [(-0.0235, -0.1435), (-0.009, -0.1375), (0.010, -0.1375), (0.0245, -0.1440)],
        "sleepy": [(-0.0170, -0.1385), (-0.006, -0.1390), (0.006, -0.1390), (0.0170, -0.1385)],
        "smug": [(-0.0220, -0.1410), (-0.006, -0.1425), (0.012, -0.1395), (0.0300, -0.1290)],
    }[name]
    path = curve(lines, 20)
    k = np.linspace(0, 1, len(path))
    mouth = inside(stroke(X, Y, path, list(0.0007 + 0.0017 * np.sin(k * np.pi) ** 0.7)))
    lip = np.exp(-((X / 0.0130) ** 2) - ((Y + 0.1525) / 0.0032) ** 2)
    shade = np.maximum(shade, lip * 0.38)

    tiles[0, 0] = np.stack([white, iris, np.clip(tone, 0, 1)], -1)
    tiles[0, 1] = np.stack([ink, shine, brow], -1)
    tiles[1, 0] = np.stack([shade, mouth, blush], -1)
    tiles[1, 1] = np.stack([closed, closed_shade, np.zeros_like(X)], -1)
    sheet = np.concatenate([np.concatenate(list(tiles[r]), 1) for r in range(2)], 0)
    image = Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8))
    image = image.resize((TILE * 2, TILE * 2), Image.BOX)
    image.save(OUT / f"{name}.png", optimize=True)
    print(name, (OUT / f"{name}.png").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, mood in MOODS.items():
        paint(name, mood)
