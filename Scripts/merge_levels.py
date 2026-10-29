#!/usr/bin/env python3
"""Merge reading-level rewrites into Globe Time fact files, then validate them.

Standard library only. A levels file holds the three easier versions of every fact of one place,
in the same order as the place's facts (see docs/READING_LEVELS_GUIDE.md):

    {
      "id": "city-abidjan",
      "levels": [
        { "starter": "...", "early": "...", "growing": "..." },
        ... 25 entries ...
      ]
    }

Usage:
  python3 Scripts/merge_levels.py LEVELS.json [LEVELS.json ...]

Merging is idempotent: running it again replaces the levels it wrote before. The fact's original
"text" is never changed. Exit code 0 when every merged file passes the validator.
"""
from __future__ import annotations

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import validate_facts  # noqa: E402


def write_place(path: str, place: dict) -> None:
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(place, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def merge(levels_path: str) -> str:
    """Returns the fact file that was updated."""
    with open(levels_path, encoding="utf-8") as handle:
        rewrite = json.load(handle)
    place_id = rewrite["id"]
    fact_path = os.path.join(validate_facts.FACTS_DIR, f"{place_id}.json")
    with open(fact_path, encoding="utf-8") as handle:
        place = json.load(handle)
    levels = rewrite["levels"]
    if len(levels) != len(place["facts"]):
        raise SystemExit(f"{levels_path}: has {len(levels)} entries but {place_id} has {len(place['facts'])} facts")
    for fact, leveled in zip(place["facts"], levels):
        fact["levels"] = {level: leveled[level] for level in validate_facts.READING_LEVELS}
    write_place(fact_path, place)
    return fact_path


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    catalog = validate_facts.load_catalog()
    problems: list[str] = []
    for levels_path in argv:
        fact_path = merge(levels_path)
        problems += validate_facts.validate_file(fact_path, catalog, require_levels=True)
    for problem in problems:
        print(problem)
    print(f"{len(argv)} place(s) merged, {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
