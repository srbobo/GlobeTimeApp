# Globe Time

A bedtime globe game for iPhone and iPad. Spin the globe as fast as you like, touch it to
stop, and hear a fact about wherever your finger landed, read aloud by an on-device neural
voice with karaoke-style captions. It recreates a family tradition: a grandparent, a globe on
the floor, and one new thing about the world every night.

## How it plays

0. **Who's exploring?** Each child creates an explorer: a name and one of two cute avatars
   (boy or girl explorer). Every launch opens on the "Who's exploring?" picker.
1. **Spin.** Flick the globe with a finger (speed and direction are yours) or tap
   *Spin it for me*. Drag up and down to lean the globe toward you.
2. **Stop.** Touch the spinning globe and it stops dead, just like a real one. A pin drops
   where your finger landed and the globe turns to face it. Tapping a still globe also
   drops the pin.
3. **Pick a level.** Chips appear for every place that has facts: continent, country,
   US state, and nearest city (or the ocean, if you splashed down).
4. **Listen.** One fact per spin is read aloud and captioned word by word. Stars on the fact
   card show how many times this explorer has seen that fact; three stars masters it.
   Facts with one or two stars come up more often so they reach three. *Spin again* starts over.

## Explorers, quiz, and streaks

- **Stars.** Every time a fact is shown to an explorer it earns a star (up to three).
  Hearing it again on the same spin does not count as a new showing.
- **Quiz.** The Quiz button builds a round of up to five questions, only from facts the
  explorer has seen three or more times. The place name is hidden and the child picks from
  three choices; the voice reads the question and choices aloud. With nothing mastered yet,
  a "Keep exploring!" screen shows the explorer with a spyglass and a button back to the globe.
- **Daily streaks.** A day counts when the explorer hears a fact or answers a quiz question.
  The flame on the header chip shows days in a row; the first activity each day shows a
  cheer. Tapping the chip opens the Explorer Log: current and best streak, the last seven
  days, days explored, facts heard, facts mastered, and a *Switch explorer* button.
- **Reading levels.** Every fact comes in four versions so kids can read on their own:
  Starter (about BR–100L), Early Reader (about 200L–400L), Growing Reader (about 450L–650L),
  and Storyteller (the original read-aloud text, about 800L and up). Each explorer has a
  level, chosen with sample sentences when the explorer is created or edited. *Easier* and
  *Harder* on the fact card reword the fact on the spot and remember the new level. Newer
  readers get bigger letters, and the quiz uses the same level. The bands are approximate
  targets enforced by sentence and word limits, not official Lexile measures; see
  [docs/READING_LEVELS_GUIDE.md](docs/READING_LEVELS_GUIDE.md).
- **Grown-up controls.** Settings lists explorers (tap to rename or change avatar or reading
  level, swipe to delete) and can reset the active explorer's stars.

Water rule: landing in an ocean is allowed, but never twice in a row. If the previous
landing was water, the next pin hops to the nearest coast.

## Content

521 places × 25 facts = 13,025 facts, all bundled offline:

| Level | Count | Source of shapes |
|---|---|---|
| Continents | 7 | Natural Earth country attributes |
| Oceans (+ Caspian Sea) | 6 | Natural Earth marine polygons (seas mapped to oceans) |
| Countries | 177 | Natural Earth 1:110m admin-0 |
| US states (+ D.C.) | 51 | Natural Earth 1:110m admin-1 |
| Cities | 280 | Natural Earth populated places + state capitals + major US cities |

Topics span culture, food and drink, religion, population, landmarks, language, geography,
history, animals, sports, music, people, science, holidays, government, and fun facts,
written for elementary-school listeners. See [docs/FACT_STYLE_GUIDE.md](docs/FACT_STYLE_GUIDE.md).

The globe texture is painted at launch from the same polygons used for hit testing, so the
picture under the pin always matches the lookup.

## Dependencies

Runtime: SwiftUI, SceneKit, AVFoundation, Core ML, CoreGraphics, plus one Swift package for the
voice: [`chatterbox-coreml`](https://github.com/iliasaz/chatterbox-coreml) (MIT, pinned to a
commit) and its dependencies (`swift-transformers`, `swift-safetensors`, `swift-huggingface`,
`perth-coreml`, `ruaccent-coreml`). Everything else is first-party.
Tooling: Xcode, Swift scripts, and Python's standard library. Map data is public domain
(Natural Earth).

## Project layout

```
GlobeTime/                 app target (Xcode 16+ synchronized folder)
  App/                     entry point, composition root, launch configuration
  Models/                  GeoLevel, FactTopic, Fact/Place, CatalogEntry, GeoCoordinate, City, Landing
  Geo/                     GeoJSON decoding, point-in-polygon, WorldAtlas lookups, LandingResolver, ocean fallback
  Globe/                   SphereMath, SphereMesh, GlobePhysics, GlobeTextureRenderer, GlobeScene, GlobeController
  Speech/                  Chatterbox engine and speaker, audio player and cache, caption timing,
                           voice catalog, family voices, recorder, device capability + speed check,
                           Apple-voice fallback (SystemSpeaker), VoiceRouter, SilentSpeaker
  Session/                 GameSession state machine, FactPicker, FactRepository, AppSettings, stores
  Explorers/               profiles, per-explorer progress, streak math, avatar artwork, picker/editor/log views
  Quiz/                    FactMasker, QuizBuilder, QuizSession, QuizView
  Views/                   RootView, GameView, GlobeView, LandingCard, FactCard, SettingsSheet, SkyBackground
  Design/                  Palette (pastels), Typography (rounded system font)
  Resources/Geo/           countries.geojson, us_states.geojson, marine.geojson, cities.json, catalog.json
  Resources/Facts/         one JSON file per place (<id>.json), 25 facts each
GlobeTimeTests/            XCTest unit tests (geometry, physics, lookups, session rules, content validation)
GlobeTimeUITests/          XCUITest end-to-end tests (spin, stop, land, pick, hear, water rule, settings)
Scripts/                   build_geo_data.py, validate_facts.py, merge_levels.py, lint.swift, lint.sh, check_strings.py, make_app_icon.swift
docs/                      fact style guide, reading levels guide
```

## Building and testing

Requires Xcode 26 (iOS 17+ deployment target).

```bash
make voice-models   # download + compile the Chatterbox voice models (~720 MB, once)
make build          # build for the iPhone simulator
make test           # unit tests
make ui-test        # end-to-end UI tests
make test-ipad      # unit + UI tests on an iPad simulator
make lint           # zero-dependency Swift linter + string catalog check (fails on findings)
make validate-facts # validate every fact file and report catalog coverage
make data           # rebuild map resources from Natural Earth (downloads once into .ne-cache)
make icon           # repaint the app icon
```

Open `GlobeTime.xcodeproj` in Xcode and run the `GlobeTime` scheme to play. The scheme's
Test action runs both the unit and UI test bundles. The app target has a *Lint* build phase
that surfaces linter findings as Xcode warnings.

### Linter

`Scripts/lint.swift` is a small Swift script (no SwiftLint needed) enforcing line length,
trailing whitespace, tabs, file and function length, force unwraps/casts/try, stray
`print`, TODOs, hardcoded colors outside the palette, `count == 0`, and `asyncAfter`.

### UI-test launch arguments

`-uiTesting` (silent speech, in-memory storage, seeded randomness),
`-initialLatitude` / `-initialLongitude` (what faces the camera at launch), `-randomSeed`,
`-explorer Name:boy|girl` (create an explorer), `-masteredPlace <place-id>` (give every fact of a
place three stars), `-pastStreakDays <n>` (pretend the explorer played the previous n days),
`-voiceMemoryGB <n>` (judge the natural voice as if the device had n GB of memory),
`-deviceConditions lowPower|hot` (pretend Low Power Mode is on, or the device is hot).

## Languages

The interface is localized into Simplified Chinese (`zh-Hans`), Hindi (`hi`), Spanish (`es`,
neutral Latin American), Arabic (`ar`, right to left) and French (`fr`), besides English. The app
follows the language iOS picked for it; a grown-up changes it in the Settings app
(Apps › Globe Time › Language), and Settings › Language in the app shows the current one with a
button that opens it.

- **Where strings live:** `GlobeTime/Localizable.xcstrings` (every on-screen and spoken string; English is
  the key, plural forms use the catalog's plural variations) and `GlobeTime/InfoPlist.xcstrings`
  (the microphone permission text). Code uses SwiftUI literals or `String(localized:)`; place names are
  inserted into sentences bare, so templates need no articles or gender agreement.
- **Adding a string:** write it in code, add its key and five translations (state `translated`) to the
  catalog. Keep the same format specifiers in every language (use `%1$@`, `%2$@` to reorder).
- **Checks:** `make lint` also runs `Scripts/check_strings.py`, which fails on a missing or empty
  translation or a mismatched `%@` / `%lld`. `LocalizedStringsTests` and `LocalizationUITests` cover
  the bundle, sample translations, and Spanish and Arabic launches.
- **Voice:** the natural voice and family voices speak English only, so other languages are read
  by Apple's voice and Settings says so. Facts and place names are translated separately
  (see `docs/TRANSLATION_GUIDE.md`).
- UI tests can launch in a language with `-AppleLanguages (es) -AppleLocale es_MX`.

## Voice

Facts are read by **Chatterbox Nano** (Resemble AI, MIT), running entirely on the device through
Core ML. Nothing is sent over the network. Run `make voice-models` once before building: it
downloads the files pinned in `Scripts/voice_models.lock.json`, checks their checksums, and
compiles them into `VoiceModels/ChatterboxNano` (bundled into the app, not committed).

- **Narrator tones:** Storyteller, Bedtime, and Adventure use Chatterbox's built-in voice with
  different pacing, pauses, and expressiveness.
- **Family voices:** in Settings, a grown-up reads a short story for about 30 seconds and the
  app clones their voice on the device. Only the voice file is kept; the recording is deleted.
  Every utterance carries Resemble AI's inaudible Perth watermark.
- Each sentence is generated while the previous one plays and is cached, so repeated facts play
  instantly. Captions highlight words using timings estimated from each sentence's audio.
- The first launch compiles the model for the Neural Engine (up to about a minute); later
  launches load in a second or two.

### Devices that can't run the natural voice

Chatterbox keeps ~720 MB of models in memory and generates speech on the Neural Engine. Even
on an iPhone 17 Pro Max it runs at roughly real time, so Globe Time decides per device
(`Speech/VoiceCapability.swift`) and otherwise reads with **Apple's built-in voice**, keeping
the narrator tones' pace, pauses, and captions:

| Device | Voice |
|---|---|
| 6 GB+ memory: iPhone 12 Pro, 13 Pro, 14 and later; iPad (A16), iPad mini (A17 Pro), every M-series iPad | Natural AI voice, measured as it runs |
| 3–4 GB: iPad 9th/10th gen, iPad mini 6, iPad Air 4; iPhone XS/XR, 11, 12, 13, 13 mini | Apple's voice; family voices can't be recorded |
| iOS simulator | Apple's voice (its Core ML can't load the model) |

- **Speed check:** after a warm-up sentence, the app times the next few. If speech is made
  slower than 0.75x real time (long gaps between sentences), Automatic switches to Apple's voice
  and Settings explains why, with a "Try the natural voice again" button.
- **Memory check:** right before loading, the app asks iOS how much memory it may still use
  and skips the model if under 1.5 GB, rather than risk iOS closing the app mid-story. The app
  carries the `increased-memory-limit` and `extended-virtual-addressing` entitlements, as the
  voice package recommends.
- **Settings › Voice engine** (capable devices only): Automatic, Natural AI voice, or Apple
  voice. Family voices are offered only while the natural voice reads.
- Apple's voice uses the best English voice installed. Adding an Enhanced or Premium voice
  (Settings › Accessibility › Spoken Content › Voices) makes it sound much better.
- **Low Power Mode and heat:** while either is on (thermal state serious or critical), Automatic
  reads with Apple's voice, the speed check pauses (a throttled device isn't judged slow for
  good), and the globe draws at 30 fps with 2x instead of 4x anti-aliasing. Everything returns
  on its own when the condition passes (`App/DeviceConditions.swift`).
- **Globe map size:** iPads with 6 GB or more get the 4096-pixel map; 3–4 GB iPads and all
  iPhones get 2048.
- UI tests can pretend a device with `-voiceMemoryGB <n>` and `-deviceConditions lowPower|hot`.

## Adding or editing facts

Edit `GlobeTime/Resources/Facts/<id>.json`, then run `make validate-facts` (or the
`FactContentTests` unit test). To add a city, add it to `EXTRA_CITIES` in
`Scripts/build_geo_data.py`, run `make data`, and write its fact file.
