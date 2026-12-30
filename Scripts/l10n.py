#!/usr/bin/env python3
"""Globe Time translation tools. Standard library only. See docs/TRANSLATION_GUIDE.md.

English fact files stay in GlobeTime/Resources/Facts/<id>.json. Each translation lives in
GlobeTime/Resources/Facts/<lang>/<lang>-<id>.json, with the 25 facts in the same order as English:

    {
      "id": "city-helsinki",
      "language": "es",
      "facts": [
        {"text": "...", "levels": {"starter": "...", "early": "...", "growing": "..."}},
        ... 25 entries ...
      ]
    }

Place names, capitals and greeting-language names live in GlobeTime/Resources/L10n/names-<lang>.json:

    {"language": "es", "places": {"<id>": "..."}, "capitals": {"<country id>": ["..."]},
     "languages": {"<English language name>": "..."}}

Usage:
  python3 Scripts/l10n.py source LANG ID [ID ...]     print English facts compactly, with glossary names
  python3 Scripts/l10n.py validate FILE [FILE ...]    check translation files (exit 1 on problems)
  python3 Scripts/l10n.py names [LANG ...]            check the name glossaries cover every place
  python3 Scripts/l10n.py status                      count translated places per language
"""
from __future__ import annotations

import glob
import json
import os
import re
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACTS = os.path.join(ROOT, "GlobeTime", "Resources", "Facts")
L10N = os.path.join(ROOT, "GlobeTime", "Resources", "L10n")
GEO = os.path.join(ROOT, "GlobeTime", "Resources", "Geo")

LANGUAGES = ["zh", "hi", "es", "ar", "fr"]
LEVELS = ["starter", "early", "growing"]
FACT_COUNT = 25

# Script each language must be written in (fraction of letters), and sentence-ending marks.
SCRIPT_RANGES = {
    "zh": [(0x4E00, 0x9FFF), (0x3400, 0x4DBF)],
    "hi": [(0x0900, 0x097F)],
    "ar": [(0x0600, 0x06FF), (0x0750, 0x077F)],
}
ENDINGS = {
    "zh": "。！？",
    "hi": "।!?.",
    "ar": ".!؟",
    "es": ".!?",
    "fr": ".!?",
}

# Length limits per level. Space-separated languages count words; Chinese counts characters.
WORD_LIMITS = {
    "starter": {"es": 18, "fr": 18, "hi": 20, "ar": 15},
    "early": {"es": 28, "fr": 28, "hi": 30, "ar": 24},
    "growing": {"es": 40, "fr": 42, "hi": 44, "ar": 34},
}
ZH_CHAR_LIMITS = {"starter": 30, "early": 48, "growing": 72}

# Words that break Kids Category rules (alcohol, tobacco, graphic violence), checked as substrings.
BANNED = {
    "es": ["vinos", "vino tinto", "copa de vino", "cerveza", "whisky", "alcohol", "tabaco", "cigarr", "matar\\b", "mató", "asesin"],
    "fr": ["vin ", "vins ", "bière", "rhum", "whisky", "alcool", "tabac", "cigar", "tuer", "assassin"],
    "ar": ["خمر", "نبيذ", "بيرة", "كحول", "تبغ", "سجائر", "قتل"],
    "hi": ["शराब", "बीयर", "व्हिस्की", "तंबाकू", "सिगरेट", "हत्या", "मार डाल"],
    "zh": ["啤酒", "葡萄酒", "白酒", "烈酒", "威士忌", "朗姆酒", "酒精", "饮酒", "喝酒", "香烟", "烟草", "杀死", "谋杀"],
}
BANNED_ALL = [
    (re.compile(r"https?://|www\."), "contains a URL"),
    (re.compile(r"[<>{}\[\]#*_|\\]"), "contains markup or symbols"),
    (re.compile(r"[%&]"), "uses % or &"),
    (re.compile(r"  "), "has a double space"),
    (re.compile(r"\b20[2-9]\d\b"), "mentions a year 2020 or later"),
    (re.compile(r"[٠-٩۰-۹०-९０-９]"), "uses non-ASCII digits (write 0-9)"),
]


def load_json(path: str):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def english(place_id: str) -> dict:
    return load_json(os.path.join(FACTS, place_id + ".json"))


def names(lang: str) -> dict:
    path = os.path.join(L10N, f"names-{lang}.json")
    return load_json(path) if os.path.exists(path) else {"places": {}, "capitals": {}, "languages": {}}


def catalog() -> dict:
    return {p["id"]: p for p in load_json(os.path.join(GEO, "catalog.json"))["places"]}


def translation_path(lang: str, place_id: str) -> str:
    return os.path.join(FACTS, lang, f"{lang}-{place_id}.json")


# ---------------------------------------------------------------- source

def cmd_source(lang: str, ids: list[str]) -> int:
    glossary = names(lang)["places"]
    places = catalog()
    for place_id in ids:
        place = english(place_id)
        chain, current = [], places.get(place_id)
        while current:
            chain.append(f"{current['name']} = {glossary.get(current['id'], '?')}")
            current = places.get(current["parentId"]) if current.get("parentId") else None
        print(f"### {place_id}  ->  write {os.path.relpath(translation_path(lang, place_id), ROOT)}")
        print("names: " + "; ".join(chain))
        for number, fact in enumerate(place["facts"], 1):
            levels = fact.get("levels", {})
            print(f"[{number}] text: {fact['text']}")
            for level in LEVELS:
                print(f"    {level}: {levels.get(level, '')}")
        print()
    return 0


# ---------------------------------------------------------------- validate

def script_share(text: str, lang: str) -> float:
    letters = [c for c in text if c.isalpha()]
    if not letters:
        return 0.0
    ranges = SCRIPT_RANGES[lang]
    hits = sum(1 for c in letters if any(lo <= ord(c) <= hi for lo, hi in ranges))
    return hits / len(letters)


def check_text(text, lang: str, level: str, english_text: str, tag: str) -> list[str]:
    problems: list[str] = []
    if not isinstance(text, str) or not text.strip():
        return [f"{tag}: missing or empty"]
    if text != text.strip():
        problems.append(f"{tag}: leading or trailing spaces")
    if unicodedata.normalize("NFC", text) != text:
        problems.append(f"{tag}: not NFC-normalized")
    if text.rstrip("\"'”»」』)） ")[-1:] not in ENDINGS[lang]:
        problems.append(f"{tag}: must end with one of {' '.join(ENDINGS[lang])}")
    for pattern, reason in BANNED_ALL:
        if pattern.search(text):
            problems.append(f"{tag}: {reason}")
    lowered = text.lower()
    for word in BANNED[lang]:
        # Latin-script entries match at the start of a word, so "matar" never hits "Matariki".
        if lang in ("es", "fr"):
            hit = re.search(r"(?<!\w)" + word, lowered)
        elif lang == "ar":
            # Whole Arabic words with optional clitics, so "بيرة" never hits "كبيرة" (big).
            hit = re.search(r"(?<![\u0621-\u064A])(?:[وفبل])?(?:ال)?" + word + r"(?:ة|ات|ه|ها)?(?![\u0621-\u064A])", lowered)
        else:
            hit = word in lowered
        if hit:
            problems.append(f"{tag}: contains '{word.strip().replace(chr(92) + 'b', '')}' (not allowed in a Kids Category app)")
    if lang in SCRIPT_RANGES:
        share = script_share(text, lang)
        if share < 0.7:
            problems.append(f"{tag}: only {share:.0%} of letters are in the {lang} script")
    elif text.strip() == english_text.strip() and len(text.split()) > 3:
        problems.append(f"{tag}: identical to the English text (not translated)")
    if lang == "zh":
        if level != "text":
            han = sum(1 for c in text if any(lo <= ord(c) <= hi for lo, hi in SCRIPT_RANGES["zh"]))
            if han > ZH_CHAR_LIMITS[level]:
                problems.append(f"{tag}: {han} Chinese characters (at most {ZH_CHAR_LIMITS[level]})")
        if re.search(r"[一-鿿][,.!?;:]", text):
            problems.append(f"{tag}: use Chinese punctuation (，。！？；：) after Chinese characters")
    elif level != "text":
        words = len(text.split())
        limit = WORD_LIMITS[level][lang]
        if words > limit:
            problems.append(f"{tag}: {words} words (at most {limit})")
    return problems


def validate_file(path: str) -> list[str]:
    name = os.path.basename(path)
    folder = os.path.basename(os.path.dirname(path))
    match = re.fullmatch(r"([a-z]{2})-(.+)\.json", name)
    if not match:
        return [f"{name}: file name must be <lang>-<place id>.json"]
    lang, place_id = match.groups()
    if lang not in LANGUAGES:
        return [f"{name}: unknown language '{lang}'"]
    if folder != lang:
        return [f"{name}: must live in Facts/{lang}/"]
    try:
        data = load_json(path)
    except (OSError, json.JSONDecodeError) as error:
        return [f"{name}: cannot read JSON ({error})"]
    try:
        source = english(place_id)
    except OSError:
        return [f"{name}: no English file for {place_id}"]
    problems: list[str] = []
    if data.get("id") != place_id:
        problems.append(f"{name}: id must be '{place_id}'")
    if data.get("language") != lang:
        problems.append(f"{name}: language must be '{lang}'")
    if set(data) - {"id", "language", "facts"}:
        problems.append(f"{name}: unexpected keys {sorted(set(data) - {'id', 'language', 'facts'})}")
    facts = data.get("facts")
    if not isinstance(facts, list) or len(facts) != FACT_COUNT:
        return problems + [f"{name}: needs exactly {FACT_COUNT} facts"]
    seen: dict[str, set] = {level: set() for level in ["text"] + LEVELS}
    for number, (fact, original) in enumerate(zip(facts, source["facts"]), 1):
        tag = f"{name} [{number}]"
        if not isinstance(fact, dict):
            problems.append(f"{tag}: must be an object")
            continue
        if set(fact) - {"text", "levels"}:
            problems.append(f"{tag}: unexpected keys {sorted(set(fact) - {'text', 'levels'})}")
        levels = fact.get("levels") if isinstance(fact.get("levels"), dict) else {}
        if set(levels) != set(LEVELS):
            problems.append(f"{tag}: levels must have exactly {', '.join(LEVELS)}")
        versions = {"text": fact.get("text"), **{level: levels.get(level) for level in LEVELS}}
        english_versions = {"text": original["text"], **original.get("levels", {})}
        for level, text in versions.items():
            problems += check_text(text, lang, level, english_versions.get(level, ""), f"{tag} {level}")
            if isinstance(text, str):
                if text in seen[level]:
                    problems.append(f"{tag} {level}: same text as another fact of this place")
                seen[level].add(text)
        starter, story = versions.get("starter"), versions.get("text")
        if isinstance(starter, str) and isinstance(story, str) and len(starter) >= len(story):
            problems.append(f"{tag}: starter must be shorter than text")
        if isinstance(starter, str) and starter == versions.get("early"):
            problems.append(f"{tag}: starter and early must differ")
    return problems


def cmd_validate(paths: list[str]) -> int:
    problems: list[str] = []
    for path in paths:
        problems += validate_file(path)
    for problem in problems:
        print(problem)
    print(f"{len(paths)} file(s), {len(problems)} problem(s)")
    return 1 if problems else 0


# ---------------------------------------------------------------- names

def cmd_names(langs: list[str]) -> int:
    places = catalog()
    overviews = load_json(os.path.join(GEO, "country_overviews.json"))["countries"]
    hello_languages = sorted({c["hello"]["language"] for c in overviews if c.get("hello")})
    problems: list[str] = []
    for lang in langs or LANGUAGES:
        path = os.path.join(L10N, f"names-{lang}.json")
        if not os.path.exists(path):
            problems.append(f"names-{lang}.json: missing")
            continue
        data = load_json(path)
        if data.get("language") != lang:
            problems.append(f"names-{lang}.json: language must be '{lang}'")
        for place_id in places:
            value = data.get("places", {}).get(place_id)
            if not isinstance(value, str) or not value.strip():
                problems.append(f"names-{lang}.json: no name for {place_id}")
            elif lang in SCRIPT_RANGES and script_share(value, lang) < 0.5:
                problems.append(f"names-{lang}.json: {place_id} name '{value}' is not in the {lang} script")
        for extra in set(data.get("places", {})) - set(places):
            problems.append(f"names-{lang}.json: {extra} is not in the catalog")
        for country in overviews:
            got = data.get("capitals", {}).get(country["id"], [])
            if len(got) != len(country["capitals"]) or not all(isinstance(c, str) and c.strip() for c in got):
                problems.append(f"names-{lang}.json: capitals for {country['id']} need {len(country['capitals'])} name(s)")
        for language in hello_languages:
            if not str(data.get("languages", {}).get(language, "")).strip():
                problems.append(f"names-{lang}.json: no name for the language '{language}'")
    for problem in problems:
        print(problem)
    print(f"{len(problems)} problem(s)")
    return 1 if problems else 0


def cmd_status() -> int:
    total = len(glob.glob(os.path.join(FACTS, "*.json")))
    for lang in LANGUAGES:
        done = len(glob.glob(os.path.join(FACTS, lang, f"{lang}-*.json")))
        print(f"{lang}: {done}/{total}")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) >= 3 and argv[1] == "source":
        return cmd_source(argv[2], argv[3:])
    if len(argv) >= 3 and argv[1] == "validate":
        return cmd_validate(argv[2:])
    if len(argv) >= 2 and argv[1] == "names":
        return cmd_names(argv[2:])
    if len(argv) == 2 and argv[1] == "status":
        return cmd_status()
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
