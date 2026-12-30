#!/usr/bin/env python3
"""Checks Globe Time's string catalogs (standard library only).

For GlobeTime/Localizable.xcstrings and GlobeTime/InfoPlist.xcstrings, every key must have a translated, non-empty
value (or plural variations) in each of zh-Hans, hi, es, ar and fr, and every translation must use the same format
specifiers as English (%@, %lld, %1$@, ...). Keys marked "shouldTranslate": false are skipped.

    python3 Scripts/check_strings.py          # exit 1 on any gap
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOGS = [ROOT / "GlobeTime" / "Localizable.xcstrings", ROOT / "GlobeTime" / "InfoPlist.xcstrings"]
LANGUAGES = ["zh-Hans", "hi", "es", "ar", "fr"]
# A plural category whose word already says the number ("one day", "two days") may leave the number out.
NUMBER_OPTIONAL_CATEGORIES = {"zero", "one", "two"}
SPECIFIER = re.compile(r"%(?:(\d+)\$)?(?:[-+ 0#]*)(?:\d+)?(?:\.\d+)?(?:l{0,2}|h{0,2}|q|z|t|j)([@dDuUxXoOfeEgGcCsSp])")


def units(node, path=()):
    """Yields (variation path, stringUnit) for a localization, descending into plural/device variations."""
    if "stringUnit" in node:
        yield path, node["stringUnit"]
    for kind, cases in node.get("variations", {}).items():
        for case, child in cases.items():
            yield from units(child, path + ((kind, case),))
    for name, child in node.get("substitutions", {}).items():
        yield from units(child.get("variations", {}).get("plural", {}).get("other", {}), path + (("sub", name),))


def specifiers(text):
    """Maps argument position (1-based) to its type. Unnumbered specifiers count up in order."""
    found, next_position = {}, 1
    for match in SPECIFIER.finditer(text):
        if match.group(0) == "%%":
            continue
        position = int(match.group(1)) if match.group(1) else next_position
        if not match.group(1):
            next_position += 1
        kind = "int" if match.group(2) in "dDuUxXoO" else match.group(2)
        found[position] = kind
    return found


def specifiers_match(got, reference, number_optional):
    """Same specifiers as English; a plural case such as "one day" may leave out the number itself."""
    if got == reference:
        return True
    if not number_optional:
        return False
    required = {position: kind for position, kind in reference.items() if kind != "int"}
    return all(reference.get(position) == kind for position, kind in got.items()) \
        and all(got.get(position) == kind for position, kind in required.items())


def english_reference(key, entry):
    """The English text(s) whose specifiers every translation must reproduce."""
    english = entry.get("localizations", {}).get("en")
    texts = [unit["value"] for _, unit in units(english)] if english else [key]
    return texts[-1] if texts else key  # "other" comes last in a plural group


def check_catalog(path):
    problems = []
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("sourceLanguage") != "en":
        problems.append(f"{path.name}: sourceLanguage must be en")
    strings = data.get("strings", {})
    checked = 0
    for key, entry in strings.items():
        if not key or entry.get("shouldTranslate") is False:
            continue
        if entry.get("extractionState") == "stale":
            problems.append(f"{path.name}: [{key}] is stale (no longer used in code); delete it")
            continue
        checked += 1
        reference = specifiers(english_reference(key, entry))
        localizations = entry.get("localizations", {})
        for language in LANGUAGES:
            localization = localizations.get(language)
            if not localization:
                problems.append(f"{path.name}: [{key}] has no {language} translation")
                continue
            found = list(units(localization))
            if not found:
                problems.append(f"{path.name}: [{key}] {language} has no string value")
            for variation, unit in found:
                label = f"{language}{''.join('.' + str(v) for _, v in variation)}"
                value = unit.get("value", "")
                if unit.get("state") != "translated":
                    problems.append(f"{path.name}: [{key}] {label} state is {unit.get('state')!r}, not translated")
                if not value.strip():
                    problems.append(f"{path.name}: [{key}] {label} is empty")
                    continue
                got = specifiers(value)
                optional = bool(variation) and variation[-1][1] in NUMBER_OPTIONAL_CATEGORIES
                if not specifiers_match(got, reference, number_optional=optional):
                    problems.append(f"{path.name}: [{key}] {label} format specifiers {got} differ from English {reference}")
    return problems, checked


def main():
    problems, total = [], 0
    for catalog in CATALOGS:
        if not catalog.exists():
            problems.append(f"{catalog.name} is missing")
            continue
        found, checked = check_catalog(catalog)
        problems += found
        total += checked
    for problem in problems:
        print(problem)
    print(f"check_strings: {total} key(s) checked, {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
