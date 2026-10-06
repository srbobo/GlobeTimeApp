# Globe Time

A bedtime globe game for iPhone and iPad. Spin the globe as fast as you like, touch it to
stop, and hear a fact about wherever your finger landed, read aloud by an on-device neural
voice with karaoke-style captions. It recreates a family tradition: a grandparent, a globe on
the floor, and one new thing about the world every night.

## How it plays

1. **Spin.** Flick the globe with a finger (speed and direction are yours) or tap
   *Spin it for me*. Drag up and down to lean the globe toward you.
2. **Stop.** Touch the spinning globe and it stops dead, just like a real one. A pin drops
   where your finger landed and the globe turns to face it. Tapping a still globe also
   drops the pin.
3. **Pick a level.** Chips appear for every place that has facts: continent, country,
   US state, and nearest city (or the ocean, if you splashed down).
4. **Listen.** A fact is read aloud and captioned word by word. *Another fact* tells a new
   one; every place has 25 and each is heard once before any repeat. *Spin again* starts over.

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

## Zero third-party dependencies

Runtime: SwiftUI, SceneKit, AVFoundation (speech), CoreGraphics. No packages.
Tooling: Xcode, Swift scripts, and Python's standard library. Map data is public domain
(Natural Earth).

## Project layout

```
GlobeTime/                 app target (Xcode 16+ synchronized folder)
  App/                     entry point, composition root, launch configuration
  Models/                  GeoLevel, FactTopic, Fact/Place, CatalogEntry, GeoCoordinate, City, Landing
  Geo/                     GeoJSON decoding, point-in-polygon, WorldAtlas lookups, LandingResolver, ocean fallback
  Globe/                   SphereMath, SphereMesh, GlobePhysics, GlobeTextureRenderer, GlobeScene, GlobeController
  Speech/                  SpeechSpeaking protocol, AVSpeechSpeaker, SilentSpeaker, VoiceSelector, CaptionHighlighter
  Session/                 GameSession state machine, FactPicker, FactRepository, AppSettings, stores
  Views/                   RootView, GameView, GlobeView, LandingCard, FactCard, SettingsSheet, SkyBackground
  Design/                  Palette (pastels), Typography (rounded system font)
  Resources/Geo/           countries.geojson, us_states.geojson, marine.geojson, cities.json, catalog.json
  Resources/Facts/         one JSON file per place (<id>.json), 25 facts each
GlobeTimeTests/            XCTest unit tests (geometry, physics, lookups, session rules, content validation)
GlobeTimeUITests/          XCUITest end-to-end tests (spin, stop, land, pick, hear, water rule, settings)
Scripts/                   build_geo_data.py, validate_facts.py, lint.swift, lint.sh, make_app_icon.swift
docs/                      fact style guide
```

## Building and testing

Requires Xcode 26 (iOS 17+ deployment target).

```bash
make build          # build for the iPhone simulator
make test           # unit tests
make ui-test        # end-to-end UI tests
make test-ipad      # unit + UI tests on an iPad simulator
make lint           # zero-dependency Swift linter (fails on findings)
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
`-initialLatitude` / `-initialLongitude` (what faces the camera at launch), `-randomSeed`.

## Voice

Facts are read by Apple's on-device neural text-to-speech. The app picks the best installed
English voice automatically (Premium > Enhanced > Standard, skipping novelty voices).
For the most natural sound, download a Premium voice such as Ava or Zoe in
*Settings › Accessibility › Spoken Content › Voices › English*. The reader, reading speed, and
auto-read can be changed in the app's settings.

## Adding or editing facts

Edit `GlobeTime/Resources/Facts/<id>.json`, then run `make validate-facts` (or the
`FactContentTests` unit test). To add a city, add it to `EXTRA_CITIES` in
`Scripts/build_geo_data.py`, run `make data`, and write its fact file.
