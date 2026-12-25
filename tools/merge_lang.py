#!/usr/bin/env python3
"""Folds the Last Lantern translation rows into the four locale files.

Run from the repository root:  python3 tools/merge_lang.py
It refuses to run if a row is malformed, if a translation is empty, or if the placeholders
(%d, %s) of a translation do not match the English key, so a broken row can never reach a build.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = ["ru", "ja", "ko", "zh_CN"]
PLACEHOLDER = re.compile(r"%[ds]")

sys.path.insert(0, os.path.join(ROOT, "tools"))
import lang_last_lantern_a as batch_a  # noqa: E402
import lang_last_lantern_b as batch_b  # noqa: E402


def main() -> int:
    rows = batch_a.ROWS + batch_b.ROWS
    merged = {}
    problems = []
    for row in rows:
        if len(row) != 5:
            problems.append("row has %d columns: %r" % (len(row), row[:1]))
            continue
        key, *values = row
        if not key:
            problems.append("empty key")
            continue
        for lang, value in zip(LANGS, values):
            if not value.strip():
                problems.append("%s: empty translation of %r" % (lang, key))
            if sorted(PLACEHOLDER.findall(key)) != sorted(PLACEHOLDER.findall(value)):
                problems.append("%s: placeholders differ for %r" % (lang, key))
        merged[key] = dict(zip(LANGS, values))
    if problems:
        for problem in problems:
            print("PROBLEM:", problem)
        return 1

    for lang in LANGS:
        path = os.path.join(ROOT, "data", "locale", lang + ".json")
        with open(path, encoding="utf-8") as handle:
            table = json.load(handle)
        before = len(table)
        for key, values in merged.items():
            table[key] = values[lang]
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(table, handle, ensure_ascii=False, indent="\t", sort_keys=True)
            handle.write("\n")
        print("%s: %d keys (%+d)" % (lang, len(table), len(table) - before))
    return 0


if __name__ == "__main__":
    sys.exit(main())
