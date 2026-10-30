# Globe Time Reading Levels Guide

Globe Time lets each explorer read facts on their own. Every fact has four versions,
from a first-sentence reader up to the original read-aloud text. A child (or grown-up)
can step a fact easier or harder right on the fact card.

| Level | Key | Who it is for | Approximate Lexile band |
|---|---|---|---|
| 1 Starter | `starter` | Pre-K and kindergarten, just starting to read (about age 4 to 5) | BR to 100L |
| 2 Early Reader | `early` | First grade (about age 6) | 200L to 400L |
| 3 Growing Reader | `growing` | Second and third grade (about age 7 to 8) | 450L to 650L |
| 4 Storyteller | `text` | Read aloud by a grown-up or the app's voice | about 800L and up |

Lexile is a trademark of MetaMetrics, and real Lexile measures come from their analyzer.
These bands are targets, not official measures. Lexile mostly rises with **longer
sentences** and **rarer words**, so the rules below control exactly those two things,
and `Scripts/validate_facts.py` checks them.

## File format

The original `text` stays as it is (it is the Storyteller level). Each fact gains a
`levels` object with the three easier versions:

```json
{
  "topic": "population",
  "text": "More than 5 million people live in Abidjan, making it one of the biggest cities in all of West Africa.",
  "levels": {
    "starter": "Lots of people live in Abidjan!",
    "early": "More than 5 million people live in Abidjan. That is a lot!",
    "growing": "More than 5 million people live in Abidjan, one of the biggest cities in West Africa."
  }
}
```

## Rules for every level

1. **Same fact, simpler words.** Each version retells the original fact. Never add a new
   detail that the original does not say, and never change what is true. It is fine
   (and expected) to drop details at easier levels.
2. **Keep the "whoa".** Keep the most surprising or delightful part of the fact.
3. **Keep the place name** when the original uses it and it fits, so the child knows
   where the fact is from. Names are always allowed, even long ones.
4. Every version ends with a period, exclamation mark, or question mark, and follows the
   same safety rules as the original facts (no URLs, markup, double spaces, violent
   words, "today", "currently", or years 2020 and later).
5. The three versions of one fact are different from each other, and no two facts of the
   same place share the same text at the same level. The Growing version must not be word-for-word the
   same as the original; split or reword it.
6. Write numbers as digits only when the level allows it (see below). Never use symbols
   like % or &.

## Level 1: Starter (BR to 100L)

For a child reading their very first books.

- 1 to 3 very short sentences, **at most 7 words each** and **at most 14 words** in all, 10 to 90 characters long.
- Mostly sight words (the, is, a, big, can, see, have, live, eat, play, go, they, it,
  you, like, many, lots) and short words a child can sound out (cat, hot, sun, fish).
- **At most one** lowercase word of 8 or more letters (names do not count).
- No big numbers. Say "lots of people", "very tall", "very old" instead.
- No commas joining ideas. Make a new sentence instead.
- Example: "The Eiffel Tower is very tall. It is in Paris!"

## Level 2: Early Reader (200L to 400L)

For a first grader who reads simple books alone.

- 1 to 3 short sentences, **at most 10 words each** and **at most 22 words** in all, 20 to 140 characters long.
- Common one- and two-syllable words. **At most two** lowercase words of 9 or more letters.
- Small, round numbers are fine ("about 1,000 feet tall", "5 million people").
- Example: "The Eiffel Tower is in Paris. It is about 1,000 feet tall!"

## Level 3: Growing Reader (450L to 650L)

For a second or third grader.

- 1 to 3 sentences, **at most 15 words each** and **at most 32 words** in all, 30 to 200 characters long.
- Everyday words plus one or two interesting new words when the fact needs them
  ("lagoon", "volcano", "cathedral").
- Example: "The Eiffel Tower in Paris is about 1,000 feet tall. That is as tall as an 81-story building!"

## How words and sentences are counted

- A sentence ends at `.`, `!`, or `?` followed by a space or the end of the text, except after a
  title ("Mr. Potato Head") or before a lowercase word ("T. rex"). Other initials ("B.B. King")
  count as a sentence end, so write around them or keep them in a short sentence.
- A word is any run of characters between spaces. Hyphenated words count as one word.
- "Lowercase word" means a word whose first letter is lowercase, so names like
  "Abidjan" or "Mediterranean" never count as long words.

## Validation

```bash
python3 Scripts/validate_facts.py GlobeTime/Resources/Facts/city-abidjan.json
python3 Scripts/validate_facts.py --require-levels   # every fact must have all three levels
```

The unit test suite (`FactContentTests`) enforces the same rules.
