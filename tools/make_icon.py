#!/usr/bin/env python3
"""Draw the app icon: Pip Halfpenny, the Spark of the Night Market.

The picture is a hand-authored vector illustration: a cel-shaded anime close-up of the fighter in
her own colours, read straight out of data/characters/pip_halfpenny.tres (copper hair tipped with
gold, green eyes, pale-blue scarf, ochre vest, gold fittings, and the blue of her Storm element in
the sparks behind her).

Run `python3 tools/make_icon.py` to rebuild res://icon.svg, the PNGs in assets/icons/ and the
Android launcher icons. Nothing is downloaded; every shape is written here.
"""

import math
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHARACTER = ROOT / "data" / "characters" / "pip_halfpenny.tres"
ICONS = ROOT / "assets" / "icons"


SIZE = 512


def read_look(path: pathlib.Path) -> dict:
    """The fighter's own colours, so the icon can never drift from the character sheet."""
    text = path.read_text()
    out = {}
    for key in ("skin", "eyes", "hair_color", "hair_tip", "main", "second", "accent", "metal"):
        match = re.search(rf"^{key} = Color\(([\d., ]+)\)$", text, re.M)
        if match:
            parts = [float(v) for v in match.group(1).split(",")]
            out[key] = "#%02X%02X%02X" % tuple(int(round(c * 255)) for c in parts[:3])
    return out


def mix(a: str, b: str, t: float) -> str:
    left = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    right = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02X%02X%02X" % tuple(int(round(x + (y - x) * t)) for x, y in zip(left, right))


def spark(cx: float, cy: float, radius: float, squash: float = 1.0) -> str:
    """A four-pointed star, the classic anime twinkle."""
    thin = radius * 0.18
    return (
        f"M {cx:.1f} {cy - radius:.1f} "
        f"Q {cx + thin:.1f} {cy - thin:.1f} {cx + radius:.1f} {cy:.1f} "
        f"Q {cx + thin:.1f} {cy + thin * squash:.1f} {cx:.1f} {cy + radius * squash:.1f} "
        f"Q {cx - thin:.1f} {cy + thin * squash:.1f} {cx - radius:.1f} {cy:.1f} "
        f"Q {cx - thin:.1f} {cy - thin:.1f} {cx:.1f} {cy - radius:.1f} Z"
    )


def bokeh(rng: list) -> str:
    out = []
    for cx, cy, r, alpha, warm in rng:
        tone = "255, 186, 96" if warm else "150, 200, 255"
        out.append(
            f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#bokeh)" '
            f'opacity="{alpha}" style="--unused: 0"/>'
        )
        out.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="rgb({tone})" opacity="{alpha * 0.5:.3f}"/>')
    return "\n    ".join(out)


def rays() -> str:
    out = []
    for i in range(5):
        angle = math.radians(-64 + i * 13)
        length = 760
        x = 512 + math.cos(angle) * length
        y = 512 + math.sin(angle) * length
        out.append(
            f'<path d="M 512 512 L {x:.0f} {y:.0f} L {x + math.cos(angle + 0.09) * length:.0f} '
            f'{y + math.sin(angle + 0.09) * length:.0f} Z" fill="#8fc4ff" opacity="0.055"/>'
        )
    return "\n    ".join(out)


def build(look: dict) -> str:
    """The picture, layer by layer. Colours come from the character sheet, geometry is written here."""
    skin = look.get("skin", "#D9A27C")
    skin_shadow = mix(skin, "#8a4630", 0.30)
    skin_deep = mix(skin, "#6d3524", 0.42)
    skin_light = mix(skin, "#ffffff", 0.26)
    blush = mix(skin, "#e8606a", 0.45)
    hair = look.get("hair_color", "#A8542A")
    hair_dark = mix(hair, "#2a1208", 0.46)
    hair_shade = mix(hair, "#57220c", 0.26)
    hair_mid = mix(hair, "#ffb877", 0.36)
    tip = look.get("hair_tip", "#F0A860")
    tip_light = mix(tip, "#fff0d8", 0.42)
    eyes = look.get("eyes", "#6A8F4A")
    iris_dark = mix(eyes, "#0f2208", 0.50)
    iris_light = mix(eyes, "#f4ffe4", 0.40)
    vest = look.get("main", "#C08A2A")
    vest_dark = mix(vest, "#241305", 0.44)
    vest_light = mix(vest, "#ffe9b0", 0.42)
    shirt = look.get("second", "#3A2C22")
    scarf = look.get("accent", "#E0EFFF")
    scarf_shadow = mix(scarf, "#5a76ad", 0.42)
    metal = look.get("metal", "#FFD84D")
    metal_dark = mix(metal, "#5c4a10", 0.38)
    line = "#221310"
    storm = "#8fc4ff"

    # Night-market backdrop ------------------------------------------------------
    sparks = []
    for i, (x, y, r) in enumerate([
        (72, 104, 17), (442, 80, 12), (478, 212, 8), (48, 268, 9), (418, 338, 6),
        (102, 388, 10), (306, 58, 8), (484, 412, 11), (26, 186, 6), (368, 30, 5), (194, 40, 6),
    ]):
        tone = metal if i % 3 else "#ffffff"
        sparks.append(f'<path d="{spark(x, y, r, 0.9)}" fill="{tone}" opacity="{0.6 if i % 2 else 0.85}"/>')
        sparks.append(f'<circle cx="{x}" cy="{y}" r="{r * 1.6:.1f}" fill="{tone}" opacity="0.08"/>')

    lamps = []
    for cx, cy, r, alpha, warm in [
        (84, 156, 46, 0.16, True), (138, 88, 24, 0.13, True), (32, 332, 58, 0.11, True),
        (458, 146, 34, 0.12, False), (494, 296, 24, 0.10, False), (414, 54, 18, 0.12, True),
        (186, 48, 18, 0.08, True), (150, 458, 64, 0.10, True), (472, 382, 30, 0.08, False),
    ]:
        tone = "255, 184, 96" if warm else "150, 200, 255"
        lamps.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="rgb({tone})" opacity="{alpha * 0.5:.3f}"/>'
                     f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="rgb({tone})" '
                     f'stroke-opacity="{alpha:.3f}" stroke-width="2"/>')
    lamps_svg = "\n    ".join(lamps)

    # Hair ------------------------------------------------------------------------
    back = ("M 140 296 C 132 196 186 130 250 126 C 320 122 368 188 366 296 "
            "C 364 358 346 414 322 456 L 178 456 C 154 414 136 358 140 296 Z")
    back_shade = ("M 300 134 C 356 164 364 232 362 296 C 360 352 344 408 322 452 "
                  "C 336 400 342 342 340 292 C 338 216 320 166 300 134 Z")
    pony = ("M 346 224 C 404 192 466 220 478 286 C 488 344 466 414 428 452 "
            "C 446 394 448 330 424 288 C 406 256 372 238 342 242 Z")
    pony_shade = ("M 404 244 C 450 264 474 318 466 372 C 460 410 444 438 428 452 "
                  "C 446 394 448 330 424 288 Z")
    pony_gloss = "M 358 232 C 404 214 446 238 460 282 C 442 256 404 238 360 244 Z"
    # Five locks over the brow, each a different length, with gold on the ends.
    locks = [
        "M 158 272 C 158 200 186 158 224 148 C 210 176 200 220 196 280 Z",
        "M 200 152 C 220 144 240 143 256 146 C 240 178 228 228 222 292 Z",
        "M 250 146 C 270 148 290 156 304 168 C 296 202 286 246 280 296 Z",
        "M 300 166 C 318 180 332 202 338 226 C 332 250 324 274 318 292 Z",
        "M 170 260 C 180 202 210 168 248 160 C 216 184 190 216 178 266 Z",
    ]
    gilded = [
        "M 186 244 L 198 238 L 194 256 Z", "M 218 256 L 230 250 L 226 270 Z",
        "M 276 258 L 288 252 L 284 272 Z", "M 316 256 L 328 250 L 322 270 Z",
        "M 170 240 L 182 234 L 178 252 Z",
    ]

    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}">
  <defs>
    <radialGradient id="night" cx="54%" cy="32%" r="82%">
      <stop offset="0%" stop-color="#432a4c"/>
      <stop offset="50%" stop-color="#231630"/>
      <stop offset="100%" stop-color="#0a0712"/>
    </radialGradient>
    <radialGradient id="lamp" cx="14%" cy="94%" r="58%">
      <stop offset="0%" stop-color="#ffb257" stop-opacity="0.6"/>
      <stop offset="55%" stop-color="#ff8a3c" stop-opacity="0.13"/>
      <stop offset="100%" stop-color="#ff8a3c" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="stormGlow" cx="82%" cy="12%" r="60%">
      <stop offset="0%" stop-color="{storm}" stop-opacity="0.40"/>
      <stop offset="100%" stop-color="{storm}" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="vignette" cx="50%" cy="46%" r="74%">
      <stop offset="60%" stop-color="#000000" stop-opacity="0"/>
      <stop offset="100%" stop-color="#05030a" stop-opacity="0.58"/>
    </radialGradient>
    <radialGradient id="iris" cx="38%" cy="30%" r="78%">
      <stop offset="0%" stop-color="{iris_light}"/>
      <stop offset="42%" stop-color="{eyes}"/>
      <stop offset="100%" stop-color="{iris_dark}"/>
    </radialGradient>
    <linearGradient id="hairGrad" x1="22%" y1="0%" x2="74%" y2="100%">
      <stop offset="0%" stop-color="{hair_mid}"/>
      <stop offset="30%" stop-color="{hair}"/>
      <stop offset="74%" stop-color="{hair_shade}"/>
      <stop offset="100%" stop-color="{hair_dark}"/>
    </linearGradient>
    <linearGradient id="lockGrad" x1="30%" y1="0%" x2="70%" y2="100%">
      <stop offset="0%" stop-color="{mix(hair, hair_mid, 0.55)}"/>
      <stop offset="52%" stop-color="{hair}"/>
      <stop offset="100%" stop-color="{hair_shade}"/>
    </linearGradient>
    <linearGradient id="ponyGrad" x1="8%" y1="0%" x2="92%" y2="100%">
      <stop offset="0%" stop-color="{mix(hair, hair_mid, 0.45)}"/>
      <stop offset="55%" stop-color="{hair}"/>
      <stop offset="100%" stop-color="{tip}"/>
    </linearGradient>
    <linearGradient id="tipGrad" x1="0%" y1="0%" x2="24%" y2="100%">
      <stop offset="0%" stop-color="{tip}"/>
      <stop offset="100%" stop-color="{tip_light}"/>
    </linearGradient>
    <linearGradient id="vestGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="{vest_light}"/>
      <stop offset="46%" stop-color="{vest}"/>
      <stop offset="100%" stop-color="{vest_dark}"/>
    </linearGradient>
    <linearGradient id="scarfGrad" x1="8%" y1="0%" x2="92%" y2="100%">
      <stop offset="0%" stop-color="#ffffff"/>
      <stop offset="52%" stop-color="{scarf}"/>
      <stop offset="100%" stop-color="{scarf_shadow}"/>
    </linearGradient>
    <linearGradient id="skinGrad" x1="26%" y1="4%" x2="74%" y2="98%">
      <stop offset="0%" stop-color="{skin_light}"/>
      <stop offset="56%" stop-color="{skin}"/>
      <stop offset="100%" stop-color="{mix(skin, skin_shadow, 0.55)}"/>
    </linearGradient>
    <clipPath id="round">
      <rect x="0" y="0" width="{SIZE}" height="{SIZE}" rx="104" ry="104"/>
    </clipPath>
    <filter id="soft" x="-40%" y="-40%" width="180%" height="180%">
      <feGaussianBlur stdDeviation="9"/>
    </filter>
    <filter id="soft2" x="-40%" y="-40%" width="180%" height="180%">
      <feGaussianBlur stdDeviation="4"/>
    </filter>
  </defs>

  <g clip-path="url(#round)">
    <rect width="{SIZE}" height="{SIZE}" fill="url(#night)"/>
    <rect width="{SIZE}" height="{SIZE}" fill="url(#stormGlow)"/>
    <rect width="{SIZE}" height="{SIZE}" fill="url(#lamp)"/>
    {rays()}
    {lamps_svg}

    <!-- Storm light behind her shoulder -->
    <path d="M 494 4 L 436 116 L 464 124 L 400 214 L 422 222 L 374 290" fill="none"
          stroke="{storm}" stroke-width="16" stroke-linecap="round" stroke-linejoin="round" opacity="0.13" filter="url(#soft)"/>
    <path d="M 494 4 L 436 116 L 464 124 L 400 214 L 422 222 L 374 290" fill="none"
          stroke="#eaf6ff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" opacity="0.85"/>

    <!-- Hair behind her head -->
    <path d="{back}" fill="url(#hairGrad)"/>
    <path d="{back_shade}" fill="{hair_dark}" opacity="0.5"/>
    <path d="{pony}" fill="url(#ponyGrad)"/>
    <path d="{pony_shade}" fill="{hair_dark}" opacity="0.55"/>
    <path d="{pony_gloss}" fill="{tip_light}" opacity="0.45"/>
    <path d="M 428 440 C 436 452 440 462 438 470 C 430 456 422 448 414 442 Z" fill="url(#tipGrad)"/>
    <path d="M 362 224 C 356 234 352 246 350 258 C 344 244 344 232 352 220 Z" fill="{hair_dark}" opacity="0.5"/>

    <!-- Shoulders: black shirt, ochre vest, one strap for the pistols -->
    <path d="M 84 512 C 92 450 130 412 196 394 L 250 384 L 304 394
             C 370 412 408 450 416 512 Z" fill="{shirt}"/>
    <path d="M 116 512 C 122 458 150 426 198 410 L 238 400 L 250 476 L 214 492
             L 194 512 Z" fill="url(#vestGrad)"/>
    <path d="M 384 512 C 378 458 350 426 302 410 L 262 400 L 250 476 L 286 492
             L 306 512 Z" fill="url(#vestGrad)"/>
    <path d="M 198 410 L 238 400 L 250 476 L 214 492 Z" fill="{vest_dark}" opacity="0.34"/>
    <path d="M 302 410 L 262 400 L 250 476 L 286 492 Z" fill="{vest_dark}" opacity="0.34"/>
    <path d="M 238 400 L 252 396 L 250 476 Z" fill="{vest_light}" opacity="0.5"/>
    <path d="M 262 400 L 248 396 L 250 476 Z" fill="{vest_light}" opacity="0.35"/>
    <path d="M 150 512 L 216 404 L 240 412 L 176 512 Z" fill="{shirt}" opacity="0.9"/>
    <path d="M 158 512 L 222 412" stroke="{metal_dark}" stroke-width="3" opacity="0.65"/>
    <circle cx="250" cy="500" r="8" fill="{metal}"/>
    <circle cx="248" cy="498" r="3.4" fill="#fff8d0"/>

    <!-- The scarf -->
    <path d="M 192 398 C 212 382 234 374 250 374 C 266 374 288 382 308 398
             C 302 428 280 444 250 444 C 220 444 198 428 192 398 Z" fill="url(#scarfGrad)"/>
    <path d="M 200 394 C 220 384 240 380 250 380 C 262 380 282 386 300 396
             C 280 406 260 410 250 410 C 236 410 214 404 200 394 Z" fill="#ffffff" opacity="0.6"/>
    <path d="M 198 412 C 216 426 234 432 250 434" fill="none" stroke="{scarf_shadow}" stroke-width="3.4" opacity="0.6"/>
    <path d="M 290 410 C 316 420 330 446 332 484 C 318 462 302 450 284 444 Z" fill="url(#scarfGrad)"/>
    <path d="M 300 422 C 314 436 322 454 324 474" fill="none" stroke="{scarf_shadow}" stroke-width="3" opacity="0.55"/>
    <circle cx="250" cy="438" r="7" fill="{metal}"/>
    <circle cx="248" cy="436" r="3" fill="#fff8d0"/>

    <!-- Neck -->
    <path d="M 224 344 L 276 344 L 286 400 C 268 414 232 414 214 400 Z" fill="{mix(skin, skin_shadow, 0.45)}"/>
    <path d="M 226 380 C 242 398 258 398 274 380 L 280 398 C 262 410 238 410 220 396 Z" fill="{skin_deep}" opacity="0.5"/>

    <!-- Face -->
    <path d="M 250 150 C 318 150 344 200 344 262 C 344 314 330 352 300 378
             C 284 392 268 398 250 398 C 232 398 216 392 200 378
             C 170 352 156 314 156 262 C 156 200 182 150 250 150 Z" fill="url(#skinGrad)"/>
    <path d="M 318 212 C 342 242 350 278 346 306 C 340 344 318 368 292 382
             C 312 360 324 330 326 296 C 328 262 322 236 318 212 Z" fill="{skin_shadow}" opacity="0.30"/>
    <path d="M 158 250 C 180 202 214 180 250 178 C 296 176 334 204 350 250
             C 326 220 292 208 250 208 C 208 208 178 222 158 250 Z" fill="{skin_shadow}" opacity="0.20"/>
    <ellipse cx="190" cy="334" rx="24" ry="10" fill="{blush}" opacity="0.34" filter="url(#soft2)"/>
    <ellipse cx="312" cy="330" rx="22" ry="9" fill="{blush}" opacity="0.30" filter="url(#soft2)"/>

    <!-- Eyes: almond whites, green irises cut by a heavy lid, one brow lifted -->
    <path d="M 172 300 C 178 274 200 262 222 264 C 238 266 246 278 248 292
             C 234 312 194 318 172 300 Z" fill="#fffdf8"/>
    <path d="M 332 296 C 326 270 304 258 282 260 C 266 262 258 274 256 288
             C 270 308 310 314 332 296 Z" fill="#fffdf8"/>
    <ellipse cx="212" cy="288" rx="17" ry="21" fill="url(#iris)"/>
    <ellipse cx="290" cy="284" rx="16.5" ry="20" fill="url(#iris)"/>
    <ellipse cx="212" cy="290" rx="7.6" ry="11" fill="#1a1110"/>
    <ellipse cx="290" cy="286" rx="7.4" ry="10.5" fill="#1a1110"/>
    <circle cx="205" cy="277" r="6.4" fill="#ffffff"/>
    <circle cx="283" cy="273" r="6.2" fill="#ffffff"/>
    <circle cx="219" cy="299" r="3.2" fill="#ffffff" opacity="0.85"/>
    <circle cx="297" cy="295" r="3" fill="#ffffff" opacity="0.85"/>
    <path d="M 198 302 C 208 300 218 294 222 286 C 218 298 210 306 199 308 Z" fill="{iris_light}" opacity="0.75"/>
    <path d="M 280 298 C 290 296 300 290 304 282 C 300 294 292 302 281 304 Z" fill="{iris_light}" opacity="0.75"/>
    <path d="M 172 300 C 178 274 200 262 222 264 C 238 266 246 278 248 292
             C 240 276 224 268 206 270 C 190 272 178 284 172 300 Z" fill="{line}"/>
    <path d="M 332 296 C 326 270 304 258 282 260 C 266 262 258 274 256 288
             C 264 272 280 264 298 266 C 314 268 326 280 332 296 Z" fill="{line}"/>
    <path d="M 172 300 C 164 300 156 296 150 288 C 160 296 166 298 176 298 Z" fill="{line}"/>
    <path d="M 332 296 C 340 296 348 292 354 284 C 344 292 338 294 328 294 Z" fill="{line}"/>
    <path d="M 180 310 C 194 320 222 320 238 312" fill="none" stroke="{line}" stroke-width="2.2" opacity="0.3" stroke-linecap="round"/>
    <path d="M 268 306 C 282 316 308 314 324 306" fill="none" stroke="{line}" stroke-width="2.2" opacity="0.3" stroke-linecap="round"/>
    <path d="M 176 252 C 194 240 220 238 238 248 L 236 258 C 218 250 196 250 180 260 Z" fill="{hair_dark}"/>
    <path d="M 264 242 C 286 232 314 236 332 250 L 328 260 C 308 246 284 242 268 250 Z" fill="{hair_dark}"/>

    <!-- Nose and smirk -->
    <path d="M 252 334 C 260 340 262 348 256 352" fill="none" stroke="{skin_deep}" stroke-width="3" stroke-linecap="round" opacity="0.75"/>
    <path d="M 236 364 C 247 375 264 375 273 366 C 268 381 242 383 236 364 Z" fill="#7d3238"/>
    <path d="M 240 369 C 249 377 261 377 269 371 C 261 376 249 376 240 369 Z" fill="#c25a64" opacity="0.85"/>
    <path d="M 268 366 L 274 363 L 272 372 Z" fill="#fffaf4"/>
    <path d="M 231 362 C 243 372 266 372 279 359" fill="none" stroke="{line}" stroke-width="2.2" opacity="0.5" stroke-linecap="round"/>
    <ellipse cx="250" cy="390" rx="12" ry="3.4" fill="{skin_shadow}" opacity="0.3" filter="url(#soft2)"/>

    <!-- Fringe: a dark under-layer of locks, five lighter locks over it, gold on the ends -->
    <path d="M 150 258 C 150 196 188 152 250 148 C 314 146 350 194 350 258
             L 334 238 L 318 262 L 300 234 L 282 266 L 262 232 L 244 268 L 226 234 L 208 266 L 190 238 L 172 260 Z"
          fill="{hair_shade}"/>
    <g>
      <path d="M 156 262 C 154 200 186 156 224 146 C 206 176 196 216 192 254 Z" fill="url(#lockGrad)"/>
      <path d="M 200 150 C 220 142 242 141 258 145 C 244 174 232 210 226 268 Z" fill="url(#lockGrad)"/>
      <path d="M 252 144 C 272 146 292 155 306 168 C 298 196 290 226 284 270 Z" fill="url(#lockGrad)"/>
      <path d="M 302 164 C 320 178 334 200 340 224 C 336 244 330 258 324 268 Z" fill="url(#lockGrad)"/>
      <path d="M 168 254 C 178 200 210 166 250 158 C 214 180 186 212 174 250 Z" fill="url(#lockGrad)"/>
      <path d="{' '.join('M ' + g for g in gilded)}" fill="url(#tipGrad)"/>
      <path d="M 206 152 C 228 146 246 146 258 150 C 240 154 220 158 208 164 Z" fill="{tip_light}" opacity="0.4"/>
      <path d="M 160 268 C 164 214 186 176 218 158 C 194 182 174 218 168 272 Z" fill="{hair_mid}" opacity="0.5"/>
    </g>
    <!-- Locks that frame the cheeks -->
    <path d="M 156 258 C 146 312 150 372 168 424 C 180 380 184 318 178 268 Z" fill="url(#hairGrad)"/>
    <path d="M 344 254 C 358 310 354 372 336 426 C 324 380 322 316 326 264 Z" fill="url(#hairGrad)"/>
    <path d="M 344 254 C 358 310 354 372 336 426 C 342 372 342 310 338 262 Z" fill="{hair_dark}" opacity="0.5"/>
    <path d="M 166 400 C 172 414 176 426 178 434 C 172 420 168 410 164 400 Z" fill="url(#tipGrad)"/>
    <path d="M 338 402 C 334 416 332 428 330 436 C 336 422 340 410 342 400 Z" fill="url(#tipGrad)"/>
    <!-- A gold pin in the fringe, the tie of the ponytail, an earring -->
    <path d="M 292 204 L 326 196 L 329 210 L 295 218 Z" fill="{metal}"/>
    <path d="M 294 208 L 325 201" stroke="{metal_dark}" stroke-width="2.2" opacity="0.65"/>
    <ellipse cx="352" cy="238" rx="11" ry="18" fill="{metal}" transform="rotate(24 352 238)"/>
    <ellipse cx="352" cy="238" rx="4.6" ry="10" fill="{metal_dark}" opacity="0.45" transform="rotate(24 352 238)"/>
    <path d="M 340 296 C 352 296 358 310 354 324 C 348 332 340 328 338 316 Z" fill="{skin_shadow}"/>
    <circle cx="348" cy="334" r="8.5" fill="none" stroke="{metal}" stroke-width="3"/>

    <!-- Rim light -->
    <path d="M 158 262 C 158 198 200 152 250 148 C 204 162 176 208 168 264
             C 162 314 168 370 184 414 C 166 370 156 318 158 262 Z" fill="#ffd9a6" opacity="0.55"/>
    <!-- Warm light catching the outside of the side lock, the way the lantern does in the market -->
    <path d="M 356 268 C 366 310 366 356 352 396" fill="none" stroke="{tip_light}" stroke-width="4"
          opacity="0.5" stroke-linecap="round"/>

    {' '.join(sparks)}
    <circle cx="466" cy="250" r="3.4" fill="#ffffff" opacity="0.9"/>
    <circle cx="60" cy="222" r="2.6" fill="{metal}" opacity="0.9"/>
    <rect width="{SIZE}" height="{SIZE}" fill="url(#vignette)"/>
  </g>
  <rect x="4" y="4" width="{SIZE - 8}" height="{SIZE - 8}" rx="100" ry="100" fill="none"
        stroke="{mix(metal, '#ffffff', 0.45)}" stroke-opacity="0.3" stroke-width="6"/>
</svg>
"""
    return svg


class Renderer:
    """Rasterises an SVG with whatever the machine has: cairosvg, or node with sharp."""

    def __init__(self) -> None:
        self.kind = "sharp"
        try:
            import cairosvg  # noqa: F401

            self.kind = "cairosvg"
        except Exception:
            pass

    def __call__(self, source: str, out: pathlib.Path, size: int) -> None:
        out.parent.mkdir(parents=True, exist_ok=True)
        if self.kind == "cairosvg":
            import cairosvg

            cairosvg.svg2png(url=source, write_to=str(out), output_width=size, output_height=size)
            return
        script = (
            "const sharp=require('sharp');"
            f"sharp({source!r},{{density:96}}).resize({size},{size}).png().toFile({str(out)!r})"
            ".then(()=>process.exit(0)).catch(e=>{console.error(e.message);process.exit(1)});"
        )
        # sharp is an npm package: `npm install sharp` once, or point NODE_PATH at an install.
        environment = dict(os.environ)
        environment.setdefault("NODE_PATH", str(ROOT / "node_modules"))
        subprocess.run(["node", "-e", script], check=True, env=environment)
        print("wrote", out.relative_to(ROOT), out.stat().st_size, "bytes")


def write_pngs(svg_path: pathlib.Path) -> None:
    render = Renderer()
    print("rasterising with", render.kind)
    ICONS.mkdir(parents=True, exist_ok=True)
    for size in (512, 192, 144, 96, 72, 48):
        render(str(svg_path), ICONS / f"icon_{size}.png", size)
    # The two layers of the adaptive icon. Godot's exporter builds the Android mipmaps from
    # these paths (see launcher_icons/* in export_presets.cfg), so no res/ tree is kept here.
    write_adaptive(svg_path, render)


def write_adaptive(svg_path: pathlib.Path, render: "Renderer") -> None:
    """Android crops adaptive icons to a circle: the foreground keeps her inside the safe zone."""
    folder = ICONS
    source = svg_path.read_text()
    # Foreground: the same picture, drawn at 72 % and centred on a transparent sheet.
    foreground = f"""<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">
  <defs><clipPath id="zone"><rect width="432" height="432"/></clipPath></defs>
  <g clip-path="url(#zone)" transform="translate(60.5 60.5) scale(0.606)">{_inner(source)}</g>
</svg>
"""
    (ICONS / "adaptive_foreground_432.svg").write_text(foreground)
    render(str(ICONS / "adaptive_foreground_432.svg"), ICONS / "adaptive_foreground_432.png", 432)
    background = """<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">
  <defs><radialGradient id="n" cx="52%" cy="38%" r="78%">
    <stop offset="0%" stop-color="#43284a"/><stop offset="55%" stop-color="#251733"/>
    <stop offset="100%" stop-color="#0d0a18"/></radialGradient></defs>
  <rect width="432" height="432" fill="url(#n)"/>
</svg>
"""
    (ICONS / "adaptive_background_432.svg").write_text(background)
    render(str(ICONS / "adaptive_background_432.svg"), ICONS / "adaptive_background_432.png", 432)
    write_drawables(folder, render)


def write_drawables(folder: pathlib.Path, render: "Renderer") -> None:
    """Documents the adaptive icon in the repository, for anyone reading the folder."""
    for name, icon in (("ic_launcher", "icon.png"), ("ic_launcher_round", "icon.png")):
        (folder / f"{name}.xml").write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/icon_background"/>\n'
            '    <foreground android:drawable="@mipmap/icon_foreground"/>\n'
            '    <monochrome android:drawable="@mipmap/icon_foreground"/>\n'
            '</adaptive-icon>\n'
        )


def _inner(source: str) -> str:
    """Everything inside the <svg> element, for nesting one drawing in another."""
    body = source[source.index(">") + 1:]
    return body[: body.rindex("</svg>")]


def main() -> int:
    if not CHARACTER.exists():
        print("the character sheet is missing:", CHARACTER, file=sys.stderr)
        return 1
    look = read_look(CHARACTER)
    print("Pip Halfpenny:", look)
    svg = build(look)
    (ROOT / "icon.svg").write_text(svg)
    print("wrote icon.svg", len(svg), "bytes")
    write_pngs(ROOT / "icon.svg")
    return 0


if __name__ == "__main__":
    sys.exit(main())
