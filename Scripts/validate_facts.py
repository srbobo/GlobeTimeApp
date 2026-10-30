#!/usr/bin/env python3
"""Validate Globe Time fact files (GlobeTime/Resources/Facts/*.json).

Standard library only. Exit code 0 when every file passes.

Usage:
  python3 Scripts/validate_facts.py                 # validate all fact files + catalog coverage
  python3 Scripts/validate_facts.py FILE [FILE...]  # validate only the given files
  python3 Scripts/validate_facts.py --coverage      # also list catalog places with no fact file
  python3 Scripts/validate_facts.py --require-levels  # every fact must have starter/early/growing text

Reading levels are described in docs/READING_LEVELS_GUIDE.md.
"""
from __future__ import annotations

import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACTS_DIR = os.path.join(ROOT, "GlobeTime", "Resources", "Facts")
CATALOG = os.path.join(ROOT, "GlobeTime", "Resources", "Geo", "catalog.json")

FACTS_PER_PLACE = 25
MIN_LEN, MAX_LEN = 40, 260
MIN_DISTINCT_TOPICS = 10

TOPICS = {
    "culture", "food", "religion", "population", "landmarks", "language", "geography",
    "history", "animals", "sports", "music", "people", "science", "holidays", "government", "fun",
}
LEVELS = {"continent", "ocean", "country", "state", "city"}
REQUIRED_TOPICS = {
    "continent": {"culture", "food", "religion", "population", "landmarks", "language", "geography", "animals"},
    "country": {"culture", "food", "religion", "population", "landmarks", "language", "geography"},
    "state": {"culture", "food", "religion", "population", "landmarks", "language", "geography"},
    "city": {"culture", "food", "religion", "population", "landmarks", "language", "geography"},
    "ocean": {"geography", "animals", "science", "history", "fun", "people"},
}
BANNED_PATTERNS = [
    (re.compile(r"https?://|www\."), "contains a URL"),
    (re.compile(r"[*_#`\[\]{}<>|]"), "contains markdown or markup characters"),
    (re.compile(r"\n|\r|\t"), "contains a line break or tab"),
    (re.compile(r"\s{2,}"), "contains double spaces"),
    (re.compile(r"^\s|\s$"), "has leading or trailing whitespace"),
    (re.compile(r"\b(kill|murder|rape|terrorist|genocide|massacre|slaughter)\w*", re.I), "contains violent vocabulary"),
    (re.compile(r"\b(as of|currently|recently|this year|last year|today)\b", re.I), "is time-sensitive wording"),
    (re.compile(r"\b(20[2-9]\d)\b"), "mentions a very recent year (facts should be timeless)"),
]
SENTENCE_END = re.compile(r"[.!?]$")
# A title ("Mr.") or a period before a lowercase word ("T. rex") does not end a sentence.
TITLE = re.compile(r"(?:Mr|Mrs|Ms|Dr)\.")

# Reading levels (easiest first). The original "text" is the fourth, Storyteller level.
# Limits target approximate Lexile bands by capping sentence length and long lowercase words.
READING_LEVELS = ("starter", "early", "growing")
LEVEL_RULES = {
    "starter": {"chars": (10, 90), "per_sentence": 7, "words": 14, "sentences": 3, "long": (8, 1)},
    "early": {"chars": (20, 140), "per_sentence": 10, "words": 22, "sentences": 3, "long": (9, 2)},
    "growing": {"chars": (30, 200), "per_sentence": 15, "words": 32, "sentences": 3, "long": None},
}


def sentences_of(text: str) -> list[str]:
    sentences, current = [], []
    words = text.split()
    for index, word in enumerate(words):
        current.append(word)
        next_word = words[index + 1] if index + 1 < len(words) else ""
        continues = TITLE.fullmatch(word) or next_word[:1].islower()
        if word[-1] in ".!?" and not continues:
            sentences.append(" ".join(current))
            current = []
    if current:
        sentences.append(" ".join(current))
    return sentences


def long_lowercase_words(text: str, min_letters: int) -> list[str]:
    words = []
    for token in text.split():
        letters = "".join(ch for ch in token if ch.isalpha())
        if letters and letters[0].islower() and len(letters) >= min_letters:
            words.append(letters)
    return words


def check_text_rules(text: str, tag: str) -> list[str]:
    """Rules shared by every level: punctuation and banned patterns."""
    errors = []
    if not SENTENCE_END.search(text):
        errors.append(f"{tag}: text must end with . ! or ?")
    for pattern, reason in BANNED_PATTERNS:
        if pattern.search(text):
            errors.append(f"{tag}: {reason}")
    return errors


def check_level(level: str, text, original: str, tag: str) -> list[str]:
    tag = f"{tag} [{level}]"
    if not isinstance(text, str):
        return [f"{tag}: must be a string"]
    rules = LEVEL_RULES[level]
    errors = check_text_rules(text, tag)
    low, high = rules["chars"]
    if not low <= len(text) <= high:
        errors.append(f"{tag}: length {len(text)} not in {low}..{high}")
    sentences = sentences_of(text)
    if len(sentences) > rules["sentences"]:
        errors.append(f"{tag}: {len(sentences)} sentences, max {rules['sentences']}")
    for sentence in sentences:
        if len(sentence.split()) > rules["per_sentence"]:
            errors.append(f"{tag}: sentence has {len(sentence.split())} words, max {rules['per_sentence']}: {sentence!r}")
    total = len(text.split())
    if total > rules["words"]:
        errors.append(f"{tag}: {total} words, max {rules['words']}")
    if rules["long"]:
        letters, allowed = rules["long"]
        long_words = long_lowercase_words(text, letters)
        if len(long_words) > allowed:
            errors.append(f"{tag}: too many long words {long_words} (max {allowed} of {letters}+ letters)")
    if text.strip().lower() == original.strip().lower():
        errors.append(f"{tag}: same as the original text")
    return errors


def load_catalog() -> dict:
    with open(CATALOG, encoding="utf-8") as handle:
        return {p["id"]: p for p in json.load(handle)["places"]}


def validate_file(path: str, catalog: dict, require_levels: bool = False) -> list[str]:
    errors: list[str] = []
    rel = os.path.relpath(path, ROOT)
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError) as exc:
        return [f"{rel}: cannot parse JSON ({exc})"]

    expected_id = os.path.splitext(os.path.basename(path))[0]
    if not isinstance(data, dict):
        return [f"{rel}: top level must be an object"]
    for key in ("id", "name", "level", "parentId", "facts"):
        if key not in data:
            errors.append(f"{rel}: missing key {key!r}")
    if errors:
        return errors
    if data["id"] != expected_id:
        errors.append(f"{rel}: id {data['id']!r} does not match filename")
    if data["level"] not in LEVELS:
        errors.append(f"{rel}: unknown level {data['level']!r}")
    entry = catalog.get(data["id"])
    if entry is None:
        errors.append(f"{rel}: id {data['id']!r} is not in catalog.json")
    else:
        if entry["name"] != data["name"]:
            errors.append(f"{rel}: name {data['name']!r} should be {entry['name']!r}")
        if entry["level"] != data["level"]:
            errors.append(f"{rel}: level {data['level']!r} should be {entry['level']!r}")
        if entry["parentId"] != data["parentId"]:
            errors.append(f"{rel}: parentId {data['parentId']!r} should be {entry['parentId']!r}")

    facts = data["facts"]
    if not isinstance(facts, list):
        return errors + [f"{rel}: facts must be a list"]
    if len(facts) != FACTS_PER_PLACE:
        errors.append(f"{rel}: has {len(facts)} facts, need exactly {FACTS_PER_PLACE}")

    seen_text = set()
    seen_prefix = set()
    topics = []
    did_you_know = 0
    seen_level_text = {level: set() for level in READING_LEVELS}
    for index, fact in enumerate(facts):
        tag = f"{rel} fact #{index + 1}"
        if not isinstance(fact, dict) or not {"topic", "text"} <= set(fact.keys()) <= {"topic", "text", "levels"}:
            errors.append(f"{tag}: must be an object with 'topic', 'text', and optional 'levels'")
            continue
        topic, text = fact["topic"], fact["text"]
        if topic not in TOPICS:
            errors.append(f"{tag}: unknown topic {topic!r}")
        topics.append(topic)
        if not isinstance(text, str):
            errors.append(f"{tag}: text must be a string")
            continue
        if not MIN_LEN <= len(text) <= MAX_LEN:
            errors.append(f"{tag}: text length {len(text)} not in {MIN_LEN}..{MAX_LEN}")
        errors.extend(check_text_rules(text, tag))
        levels = fact.get("levels")
        if levels is None:
            if require_levels:
                errors.append(f"{tag}: missing reading levels")
        elif not isinstance(levels, dict) or set(levels.keys()) != set(READING_LEVELS):
            errors.append(f"{tag}: levels must have exactly {list(READING_LEVELS)}")
        else:
            for level in READING_LEVELS:
                errors.extend(check_level(level, levels[level], text, tag))
                level_text = levels[level].lower() if isinstance(levels[level], str) else ""
                if level_text in seen_level_text[level]:
                    errors.append(f"{tag} [{level}]: duplicate text at this level")
                seen_level_text[level].add(level_text)
            if len({str(levels[level]).lower() for level in READING_LEVELS}) < len(READING_LEVELS):
                errors.append(f"{tag}: two reading levels have the same text")
        lowered = text.lower()
        if lowered in seen_text:
            errors.append(f"{tag}: duplicate text")
        seen_text.add(lowered)
        prefix = lowered[:30]
        if prefix in seen_prefix:
            errors.append(f"{tag}: starts like another fact (first 30 chars repeat)")
        seen_prefix.add(prefix)
        if lowered.startswith("did you know"):
            did_you_know += 1
    if did_you_know > 3:
        errors.append(f"{rel}: too many facts start with 'Did you know' ({did_you_know}, max 3)")
    distinct = set(topics)
    if len(distinct) < MIN_DISTINCT_TOPICS:
        errors.append(f"{rel}: only {len(distinct)} distinct topics, need at least {MIN_DISTINCT_TOPICS}")
    level = data["level"]
    if level in REQUIRED_TOPICS:
        missing = REQUIRED_TOPICS[level] - distinct
        if missing:
            errors.append(f"{rel}: missing required topics for {level}: {sorted(missing)}")
    return errors


def main(argv: list[str]) -> int:
    show_coverage = "--coverage" in argv
    require_levels = "--require-levels" in argv
    files = [a for a in argv if not a.startswith("--")]
    catalog = load_catalog()
    if not files:
        files = sorted(glob.glob(os.path.join(FACTS_DIR, "*.json")))
        show_coverage = True
    all_errors: list[str] = []
    for path in files:
        all_errors.extend(validate_file(path, catalog, require_levels))
    for err in all_errors:
        print(err)
    if show_coverage:
        have = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(FACTS_DIR, "*.json"))}
        missing = sorted(set(catalog) - have)
        extra = sorted(have - set(catalog))
        print(f"coverage: {len(have & set(catalog))}/{len(catalog)} catalog places have fact files")
        if missing:
            print(f"missing fact files ({len(missing)}): {' '.join(missing)}")
        if extra:
            print(f"fact files not in catalog ({len(extra)}): {' '.join(extra)}")
            all_errors.extend(extra)
        if missing and files is not None and "--strict" in argv:
            all_errors.extend(missing)
    print(f"{len(files)} file(s) checked, {len(all_errors)} problem(s)")
    return 1 if all_errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
