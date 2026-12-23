#!/usr/bin/env python3
"""Cuts the CJK fallback fonts down to the standard everyday character sets.

    pip install fonttools
    python3 tools/build_fonts.py <folder with the three full TTFs>

Sources (SIL Open Font License 1.1): the npm packages @expo-google-fonts/m-plus-rounded-1c,
noto-sans-sc and noto-sans-kr. The results are committed, so builds never need this script.
Every character used in data/locale is always kept as well. The Chinese font also carries the
Japanese ones, because M PLUS lacks a few rare kanji.
"""
import pathlib
import sys

from fontTools import subset

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "fonts"


def table(codec, first, last):
    found = set()
    for a in range(first, last + 1):
        for b in range(0xA1, 0xFF):
            try:
                found.add(bytes([a, b]).decode(codec))
            except UnicodeDecodeError:
                pass
    return found


COMMON = {chr(c) for c in range(0x20, 0x7F)} | set("·×–—‘’“”…、。「」『』〈〉《》【】！？，：；（）％＋～ー・々")
KANA = {chr(c) for c in range(0x3041, 0x3100)}
CYRILLIC = {chr(c) for c in range(0x400, 0x460)}
USED = {code: set((ROOT / "data/locale" / (code + ".json")).read_text("utf-8")) for code in ("ru", "zh_CN", "ja", "ko")}
FONTS = {
    "MPLUSRounded1c_800ExtraBold.ttf": ("MPLUSRounded1c-Subset.ttf", KANA | CYRILLIC | table("euc_jp", 0xB0, 0xCF) | USED["ja"] | USED["ru"]),
    "NotoSansSC_700Bold.ttf": ("NotoSansSC-Subset.ttf", table("gb2312", 0xB0, 0xD7) | USED["zh_CN"] | USED["ja"]),
    "NotoSansKR_700Bold.ttf": ("NotoSansKR-Subset.ttf", table("euc_kr", 0xB0, 0xC8) | USED["ko"]),
}

for source, (target, characters) in FONTS.items():
    path = next(pathlib.Path(sys.argv[1]).rglob(source))
    options = subset.Options(layout_features=["kern", "mark", "mkmk", "ccmp", "locl"], hinting=False, notdef_outline=True)
    font = subset.load_font(str(path), options)
    cutter = subset.Subsetter(options)
    cutter.populate(text="".join(characters | COMMON))
    cutter.subset(font)
    subset.save_font(font, str(OUT / target), options)
    print(target, (OUT / target).stat().st_size // 1024, "KB", len(characters | COMMON), "characters")
