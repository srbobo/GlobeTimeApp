# Globe Time Fact Style Guide

Every place in Globe Time (continent, ocean, country, US state, city) has exactly
**25 facts** stored in `GlobeTime/Resources/Facts/<place-id>.json`. Facts are read
aloud by the app's voice and shown as captions, so they must sound natural when spoken.

## Who the facts are for

Elementary-school children (about ages 5 to 11) sitting on the floor with a globe at
bedtime, hearing a grandparent share something wonderful about the world. Facts should
make a child say "whoa!" or "I want to go there!"

## File format

```json
{
  "id": "country-fra",
  "name": "France",
  "level": "country",
  "parentId": "continent-europe",
  "facts": [
    { "topic": "landmarks", "text": "The Eiffel Tower in Paris is about 1,000 feet tall, as tall as an 81-story building!" },
    { "topic": "food", "text": "French bakers make long, crusty loaves called baguettes, and many families buy a fresh one every single day." }
  ]
}
```

- `id`, `name`, `level`, and `parentId` must match `GlobeTime/Resources/Geo/catalog.json` exactly.
- `facts` must contain exactly 25 objects, each with `topic`, `text`, and `levels` (the three easier
  reading-level versions of `text`; see `docs/READING_LEVELS_GUIDE.md`).

## Topics

Allowed `topic` values:

`culture`, `food`, `religion`, `population`, `landmarks`, `language`, `geography`,
`history`, `animals`, `sports`, `music`, `people`, `science`, `holidays`, `government`, `fun`

Every place must use at least **10 distinct topics**.

Required topics by level (each must appear at least once):

| Level | Required topics |
|---|---|
| continent | culture, food, religion, population, landmarks, language, geography, animals |
| country, state, city | culture, food, religion, population, landmarks, language, geography |
| ocean | geography, animals, science, history, fun, people |

Spread the rest across history, animals, sports, music, people, science, holidays, government, fun.

## Writing rules

1. **One or two short sentences per fact**, 40 to 260 characters. Simple words a
   second grader could follow when hearing them read aloud.
2. **Timeless and true.** Only include facts you are highly confident about. Prefer
   geography, landmarks, traditional foods, languages, animals, famous history, and
   culture. Avoid anything that changes (current leaders, prices, sports champions,
   recent events). Never mention years 2020 or later. Round numbers and say "about":
   "about 68 million people", "more than 400 kinds of cheese".
3. **Units for an American family:** use feet, miles, and pounds first; metric in
   parentheses is optional. Example: "about 29,000 feet (8,800 meters) tall".
4. **Warm grandparent voice.** Friendly, curious, concrete. Comparisons kids
   understand: "as long as three school buses", "heavier than a car". At most 3 facts
   per place may start with "Did you know".
5. **Kind and respectful.** Describe religions neutrally ("Many people in Thailand are
   Buddhist, and the country has thousands of beautiful temples"). No stereotypes, no
   politics, no graphic war or violence, nothing scary for bedtime. History facts can
   mention explorers, inventions, ancient wonders, and "a long time ago" events.
6. **Pronounceable.** Spell names so an English text-to-speech voice reads them well.
   Avoid abbreviations (write "Saint", "Mount", "Doctor"). No symbols, markdown, URLs,
   quotation marks around whole sentences, line breaks, or double spaces. Use plain
   apostrophes and commas; an exclamation mark is fine now and then.
7. **No duplicates.** Each of the 25 facts must teach something different, and no two
   facts may begin with the same 30 characters.
8. **Place-specific.** A city's facts are about that city (not just its country).
   A state's facts are about that state. Mention the parent only when it adds meaning.
9. **End every fact with a period, exclamation mark, or question mark.**

## Validation

Run the validator after writing or editing fact files:

```bash
python3 Scripts/validate_facts.py GlobeTime/Resources/Facts/country-fra.json
```

With no arguments it validates every file and reports catalog coverage. The unit test
suite (`FactContentTests`) enforces the same rules at build time.
