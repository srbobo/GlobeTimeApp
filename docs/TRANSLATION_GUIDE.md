# Globe Time Translation Guide

Globe Time ships in English plus five languages: Simplified Chinese (`zh`), Hindi (`hi`), Spanish (`es`),
Arabic (`ar`, right to left) and French (`fr`). English stays the source. Every translated fact keeps all
four reading levels, so a child can still step a fact easier or harder.

The readers are children about 4 to 11 years old, at bedtime, with a grown-up. Captions are read on screen and
read aloud by the device's voice, so text must sound natural when spoken.

## Files

- Facts: `GlobeTime/Resources/Facts/<lang>/<lang>-<place id>.json`, 25 facts in the same order as English.
  Each fact has `text` (the Storyteller level) and `levels` with `starter`, `early` and `growing`.
  See the format at the top of `Scripts/l10n.py`.
- Names: `GlobeTime/Resources/L10n/names-<lang>.json` holds every place name, capital and greeting language.
  Facts must use these exact names for places.

Tools:

```bash
python3 Scripts/l10n.py source es city-helsinki country-fin   # English facts plus glossary names
python3 Scripts/l10n.py validate GlobeTime/Resources/Facts/es/es-city-helsinki.json
python3 Scripts/l10n.py names                                  # check the glossaries
python3 Scripts/l10n.py status
```

## Rules for every language

1. **Translate each level from its own English version.** Starter from starter, early from early, and so on.
   Do not add details the English version of that level does not have, and keep the "whoa" part.
2. **Write naturally for children in that language,** not word for word. Short sentences, everyday words.
   Each level stays simpler than the one above it; starter is always the shortest.
3. **Metric units.** Convert feet, miles, pounds, gallons and °F into meters, kilometers, kilograms, liters
   and °C, rounded the way a child would say it ("about 1,000 feet" becomes "about 300 meters"). Use the same
   rounded number at every level of one fact.
4. **Digits 0-9 only** (no Arabic-Indic, Devanagari or full-width digits). No years 2020 or later, no `%` or `&`
   (write the word), no URLs, markup or emoji.
5. **Place names** come from the glossary. Other proper names (people, landmarks, foods, festivals) use the
   usual name in that language, or a simple transliteration.
6. **English-only wordplay** (rhymes, puns, "the word X means Y in English") is retold so it makes sense:
   keep the foreign word and explain it in the target language.
7. **Kids Category safety.** No alcohol, tobacco, gambling, weapons in use, blood or killing, matching the
   English facts. If an English fact is borderline, soften it the same way the English does.
8. **Same fact, same truth.** Never change what is true. If an English fact looks wrong, translate it anyway
   and report it.
9. **Centuries:** English "the 1700s" means the whole century, not one decade: write "el siglo XVIII",
   "le XVIIIe siècle", "18世纪", "18वीं सदी", "القرن الثامن عشر". Only "the 1920s" style (ending in -20s, -30s...) is a decade.
10. **Translate every place in your list.** Check that each one has a file before you report.
11. No two facts of a place may share the same text at the same level, and starter must differ from early.

## Length limits (checked by the validator)

| Level | es, fr | hi | ar | zh (Chinese characters) |
|---|---|---|---|---|
| starter | 18 words | 20 words | 15 words | 30 |
| early | 28 words | 30 words | 24 words | 48 |
| growing | 40 words | 44 words | 34 words | 72 |

`text` (Storyteller) has no limit beyond staying close to the English length.

## Per language

- **Chinese (`zh`)**: Simplified characters, Mainland usage. Chinese punctuation `，。！？：；“”`. Large numbers
  with 万 and 亿 ("500万人"). Starter uses very common characters; no pinyin.
- **Hindi (`hi`)**: Devanagari, everyday spoken Hindi (prefer common words over heavily Sanskritized ones).
  End sentences with `।` (or `!` `?`). Large numbers with लाख and करोड़ ("50 लाख लोग").
- **Spanish (`es`)**: neutral Latin American Spanish, `ustedes` not `vosotros`, opening `¡` and `¿`.
- **Arabic (`ar`)**: simple Modern Standard Arabic, no full vowel marks. Arabic punctuation `،` and `؟`;
  a sentence ends with `.` `!` or `؟`.
- **French (`fr`)**: standard French, `tu` when speaking to the child, a normal space before `!` `?` `:` `;`
  (e.g. "C'est grand !").
