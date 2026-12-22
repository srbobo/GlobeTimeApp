# Globe Time: App Store submission kit

Everything to copy into App Store Connect, in the order the screens appear. Character counts are
checked against Apple's limits. Items marked **TODO** need something only you can do.

- Developer: Sam Bobo (individual account, team S6CB82Q8AN)
- Release: version 1.0 (build 1), free, Kids Category ages 6–8, English (U.S.)
- Website: https://www.sambobo.com/globetime/ (on sambobo.com; see "Hosting the website")

---

## 0. Before you start (one-time setup)

1. ✅ **Support email:** globetimeappsupport@sambobo.com (shown on the privacy and support pages).
2. ✅ **Website live on sambobo.com** (the `globetime/` folder of the sambobo.com site):
   - https://www.sambobo.com/globetime/privacy.html
   - https://www.sambobo.com/globetime/support.html
3. **Register the App ID.** Go to developer.apple.com › Certificates, Identifiers & Profiles ›
   Identifiers › +.
   - Choose App IDs › App.
   - Description: `Globe Time`. Bundle ID (Explicit): `com.globetime.app`.
   - Under Capabilities, tick **Increased Memory Limit** and **Extended Virtual Addressing**.
     The on-device voice needs both.
   - If `com.globetime.app` is already taken, use `com.sambobo.globetime` instead. In that case,
     change `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode project to match.
4. **Build with the voice models present.** Worktrees don't have them. Run `make voice-models`, or
   clone them from the main checkout. Without the models the app silently ships with Apple's voice
   only. Then use Xcode › Product › Archive › Distribute App › App Store Connect › Upload.
5. **Test on TestFlight first.** Try a real iPhone and a real iPad, including recording a family
   voice. The voice cannot run in the Simulator.

---

## 1. New App (App Store Connect › Apps › +)

| Field | Value |
|---|---|
| Platforms | iOS |
| Name | `Globe Time` |
| Primary Language | English (U.S.) |
| Bundle ID | `com.globetime.app` |
| SKU | `globetime-ios-001` |
| User Access | Full Access |

The App Store name must be unique. If `Globe Time` is taken, use one of these (the home-screen
name stays "Globe Time"):
- `Globe Time: Spin & Learn` (24 chars)
- `Globe Time – World Facts` (24 chars)

---

## 2. App Information

| Field | Value |
|---|---|
| Subtitle (30) | `Spin the globe, hear a fact` (27) |
| Category, Primary | Education |
| Category, Secondary | Reference (optional) |
| Content Rights | **Yes**, it contains third-party content, and I have the necessary rights. Map shapes are public-domain Natural Earth data; the voice model is MIT-licensed; flags are Apple's system emoji. |
| Age Rating | See section 5 |
| Digital Services Act (EU) | **I am not a trader.** It's a free app from an individual, not a business. |

---

## 3. Pricing and Availability

- **Price:** Free (USD 0).
- **Availability:** All countries and regions.
- **Apple silicon Mac and Apple Vision Pro: turn both OFF.** iPad apps are offered on those
  devices by default. Globe Time hasn't been tested there, and the voice model is memory-hungry.

---

## 4. App Privacy

**Privacy Policy URL**
```
https://www.sambobo.com/globetime/privacy.html
```

**Data collection.** Click Get Started, choose **"No, we do not collect data from this app"**,
click Save, then **Publish**.

Apple defines "collect" as sending data off the device. Explorer names, progress, and family voice
profiles never leave it, so the answer is truthful. The privacy manifest in the app
(`GlobeTime/PrivacyInfo.xcprivacy`) says the same.

---

## 5. Age Rating (App Information › Age Rating › Edit)

**Step 1: In-app controls and capabilities.** Leave every box unticked:
Parental Controls, Age Assurance, Unrestricted Web Access, User-Generated Content, Social Media,
Messaging and Chat, Shared Location, and Advertising.
- The parental gate is not a "Parental Controls" feature; it only keeps young children out of
  Settings.
- The only links out of the app are the privacy and help pages, both behind the gate. That is not
  unrestricted web access.

**Step 2: Content**

| Question | Answer | Why |
|---|---|---|
| Profanity or Crude Humor | None | |
| Horror/Fear Themes | None | |
| Alcohol, Tobacco, or Drug Use or References | None | The 12 facts that mentioned wine, rum, whiskey, or pubs were reworded for this release. |
| Dating and Relationships | None | |
| Medical or Treatment Information | None | |
| Health or Wellness Topics | None | |
| Mature or Suggestive Themes | None | ⚠️ Judgment call, see below |
| Sexual Content or Nudity | None | |
| Graphic Sexual Content and Nudity | None | |
| Cartoon or Fantasy Violence | None | |
| Realistic Violence | None | |
| Prolonged Graphic or Sadistic Realistic Violence | None | |
| Guns or Other Weapons | None | ⚠️ Judgment call, see below |
| Gambling | No | |
| Simulated Gambling | None | |
| Contests | Infrequent | The quiz is a short, single-player trivia round. Apple counts trivia quizzes as contests. "Infrequent" still rates 4+. |
| Loot Boxes | No | |

⚠️ **About the two judgment calls.** About 20 of the 13,025 facts mention history in passing.
Examples: Anne Frank hiding "during a war", a WWII memorial in Honiara, cannonballs that hit South
Carolina's State House, and a statue holding a sword. None of them describe or show violence. They
are educational history for children, so "None" is the honest answer. If App Review disagrees,
they will say so and you can change these to "Infrequent", which rates 9+.

**Step 3: Age categories.** Choose **Made for Kids**, age range **6–8**.
- This choice can't be undone after approval, and every future update must follow the Kids rules.
- The expected calculated rating is **4+**.

---

## 6. Version 1.0: product page (iOS App › 1.0 Prepare for Submission)

### Promotional Text (170)
```
A bedtime tradition for curious kids: spin the globe, stop it with a finger, and hear a fact about wherever you land. No ads, no accounts, and nothing leaves your device.
```

### Description (4000)
```
Spin the globe. Stop it with a finger. Hear something new about the world.

Globe Time turns a family bedtime tradition into an app: a grandparent, a globe on the floor, and one new thing about the world every night. Kids flick the globe as fast as they like and touch it to stop. A pin drops right where their finger landed, and a friendly voice reads a fact about that place, with each word lighting up as it is spoken.

13,025 FACTS ABOUT 521 PLACES
Every continent, ocean, and country, all 50 US states plus Washington, D.C., and 280 cities. Facts cover food, animals, landmarks, languages, music, sports, holidays, science, history, and more, written for elementary-school kids.

MEET EACH COUNTRY
Land on a country to see its flag, its capital, and how to say hello in its language, with an easy sound-it-out spelling.

FOUR READING LEVELS
Every fact comes in four versions, from Starter for brand-new readers to Storyteller for confident ones. Newer readers get shorter sentences and bigger letters. Tap Easier or Harder to change the level on the spot.

AN EXPLORER FOR EVERY CHILD
Each child gets an explorer with their own name, avatar, and reading level. Every fact earns a star each time it is heard, and three stars means it is mastered.

QUIZ AND DAILY STREAKS
Mastered facts unlock a gentle quiz where kids guess the place. A daily streak and the Explorer Log celebrate exploring a little every day.

FAMILY VOICES
A grown-up can record a short story so Globe Time reads facts in Grandpa's or Mom's voice. The voice is made on the device and never leaves it.

PRIVATE AND OFFLINE BY DESIGN
• No ads, no in-app purchases, no accounts
• No data collected and no tracking
• Works without the internet: every fact, map, and voice is inside the app
• Grown-up settings sit behind a parental gate

A natural AI voice runs right on newer iPhones and iPads. Older devices use Apple's built-in voice. Because the voice is built in, the download is large, so Wi-Fi is recommended.
```

### Keywords (100 bytes, commas, no spaces)
```
geography,world,map,countries,kids,bedtime,learn,atlas,states,capitals,flags,quiz,reading,earth
```
Words already in the name and subtitle (globe, time, spin, hear, fact) are left out because Apple
indexes those anyway.

### Support URL
```
https://www.sambobo.com/globetime/support.html
```

### Marketing URL (optional)
```
https://www.sambobo.com/globetime/
```

### Version / Copyright
- Version: `1.0`
- Copyright: `2026 Sam Bobo` (Apple adds the © itself)

### Screenshots (folder: `AppStoreKit/screenshots/`)

| App Store Connect slot | Folder | Size |
|---|---|---|
| iPhone 6.9" display | `iphone-6.9/` | 1320 × 2868 |
| iPhone 6.3" display (required) | `iphone-6.3/` | 1206 × 2622 |
| iPad 13" display (required) | `ipad-13/` | 2752 × 2064 (landscape) |
| iPhone Duo, outer display | `iphone-duo-outer/` | 1398 × 2034 |
| iPhone Duo, inner display | `iphone-duo-inner/` | 2853 × 2007 (landscape) |

**iPhone Duo** screenshots are optional today. Adding them puts a "made for iPhone Duo" badge on
the product page. **From April 2027 they are required for any app built with the iOS 27.1 SDK or
later**, and this project builds with Xcode 27.3, so the first update after that date needs them.
The Duo has two screens, so App Store Connect has one slot for each: the small outer screen (phone
closed) and the large inner screen (phone open). The inner screen sits landscape when the phone is
open, so those shots are landscape, which Apple accepts.

The app's layout was fixed for the Duo after build 1.0 (1) was uploaded. On the narrow outer
screen, Easier and Harder used to break mid-word, and they now drop their icons there instead. On the
inner screen, the title used to wrap and now stays on one line. **Upload a new build (build 2)
before submitting**, so the Duo screenshots match what reviewers and Duo owners see. Build 3 adds
Larger Text and Reduced Motion support, and build 4 adds the contrast fix and accessible mode (see
section 7), so submit build 4 or later.

To regenerate: close the iPhone Duo simulator and run `make screenshots-duo SCREEN=outer`, then
open it and run `make screenshots-duo SCREEN=inner`.

Upload all six from each folder, in file-name order:
1. A fact read aloud (Japan)
2. Meet the country (Kenya)
3. Big letters for new readers (Brazil)
4. The quiz
5. Who's exploring?
6. Explorer Log and streak

To regenerate after the app changes, run `make screenshots`.

### Creative assets: product page header and search results (folder: `AppStoreKit/creative-assets/`)

These are new in iOS 27 (October 2026). They are **optional** and separate from the screenshots.
You can change them at any time without submitting a new version. Upload them in App Store Connect
under your app's App Store assets (the Asset Library), then attach them to version 1.0. Check them
with the product page preview tool before saving.

| Placement | File | Size | Apple's art safe area |
|---|---|---|---|
| Product page header (21:9) | `header-3840x1646.png` | 3840 × 1646 | 1646 × 661 at (1097, 493) |
| Search results (3:2) | `search-results-3840x2560.png` | 3840 × 2560 (the maximum) | 2168 × 1030 at (836, 765) |

- Both are PNGs in sRGB with no alpha channel, as Apple requires.
- The art is the in-app globe, drawn from the app's own map data and pastel palette, with a pin
  on Kenya and "hello" bubbles from the country cards (Hola, Bonjour, Jambo, Konnichiwa).
- The globe and pin sit inside Apple's safe area, so they survive cropping on every device. The
  clouds, moon, stars and bubbles in the header are background art and may be cropped on iPhone.
  In the search results tile, the bubbles are inside the safe area too.
- The art follows Apple's asset best practices: no prices, URLs, © symbols, awards or other
  platforms' logos, and only 4+ imagery. The only words are the four greetings. If you add a
  listing language later, Apple asks that text in the art be localized.
- We did not make the optional 16:9 "universal" asset (5244 × 2950), which can fill both slots.
  Two dedicated images give each placement a better layout.
- To repaint them, run `make store-art`. To also write copies with the safe area outlined in red,
  run `make store-art GUIDES=1`, then delete the `guides/` folder before uploading.

### App Review Information
| Field | Value |
|---|---|
| Sign-in required | **Off** (the app has no accounts) |
| Contact first / last name | Sam / Bobo |
| Phone | **TODO** (+1 format) |
| Email | **TODO** (private to Apple; your Apple ID email is fine) |
| Attachment | none needed |

**Notes (4000 bytes)**
```
Thank you for reviewing Globe Time, a bedtime geography app for children ages 6-8.

ACCOUNTS AND DATA
- No sign-in or account. The app is fully offline: it makes no network requests and contains no ads, analytics, or tracking SDKs. It collects no data.

HOW TO PLAY
- On first launch, create an explorer (type any name, pick an avatar, tap "Let's explore!").
- Tap "Spin it for me" (or flick the globe), then touch the spinning globe to stop it.
- Tap a place chip (continent, country, state, city) to hear a fact.
- The Quiz button unlocks once a fact has been heard three times (three stars).

PARENTAL GATE
- The gear button (next to the Quiz button) opens Settings behind a parental gate: a multiplication question written in words, answered on a number pad. Example: "What is seven times eight?" -> type 56. A wrong answer brings a new question.
- Settings contains the only links out of the app (our privacy policy and support pages), plus the microphone feature described below.

ON-DEVICE VOICE
- Facts are read aloud by an on-device text-to-speech model (Chatterbox Nano by Resemble AI, MIT license) running with Core ML.
- The model files are bundled in the app, which is why the download is large. Nothing is downloaded after install, and no executable code is downloaded.
- The first fact after install takes about a minute while the voice prepares.
- On devices with less memory, in Low Power Mode, or when the device is hot, the app uses Apple's AVSpeechSynthesizer instead.
- The increased-memory-limit and extended-virtual-addressing entitlements let the voice model load.

FAMILY VOICES (MICROPHONE)
- In Settings > Family voices, a grown-up can record about 30 seconds of a short story so facts are read in their voice.
- Recording stays disabled until the person turns on "This is my voice, or the person reading has said yes".
- The microphone is used only while recording. The raw recording is deleted once the voice profile is made on the device.
- Voice profiles never leave the device and can be deleted in Settings.
- All speech the app generates carries an inaudible Perth watermark that marks it as AI-generated.

CONTENT
- 13,025 educational facts about 521 places, each written at four reading levels, reviewed for young children.
```

### Version Release
Choose **Manually release this version**. After approval you can check the live listing before
pressing Release.

---

## 7. Optional extras

- **Accessibility (App Accessibility › Accessibility Nutrition Labels):** voluntary for now. Build 3
  adds **Larger Text** and **Reduced Motion** support, so once build 3 is the one submitted, tick
  those two for both iPhone and iPad. Text follows the system text size, reaching at least double
  size, and the screens rearrange at the largest sizes. With Reduce Motion on, spins are calmer, the
  pin appears without bouncing, and slides become fades. `AccessibilityUITests` checks both. Leave the
  other features unticked until each is checked (VoiceOver needs a pass on a real device first).
  Build 4 also fixes contrast, so **Sufficient Contrast** can be ticked once build 4 is the one
  submitted. Words, icons and white-on-coral buttons now use a deeper coral (`Palette.coralDeep`), filled
  stars get a gold outline, and `PaletteContrastTests` plus the `low_contrast_coral` lint rule guard it.
  The same build adds **accessible mode** (Settings › Accessibility). In that mode the globe ignores
  touches, and a Spin button turns it and lands by itself after 4 seconds on a random visible spot. That
  makes every step a button press, which VoiceOver, Voice Control and Switch Control can reach. Still,
  test those on a device before ticking them. All five screenshot sets were regenerated for build 4
  (darker coral buttons), so upload them again with build 4.
- **App Preview video:** optional. 15–30 seconds, recorded on a device. Spin → stop → fact read
  aloud would work well.

---

## 8. Things to know (legal / policy)

- **Kids Category is permanent** for this app once approved. Every future update must keep:
  - no ads or analytics,
  - no data leaving the device,
  - a parental gate in front of links out of the app or purchases.
- **US state age laws (Texas, Utah, Louisiana, 2026).** Apple handles age checks and parental
  consent for downloads. Your part is to keep the age rating accurate. If you ever add something
  that changes the rating (for example online features), read Apple's Declared Age Range guidance
  first. With no accounts and no data, Globe Time has nothing else to do today. This is not legal
  advice.
- **Name and icon:** don't use "For Kids" or "for Children" anywhere except as permitted for Kids
  Category apps. The current copy doesn't.

---

## Hosting the website (sambobo.com)

Since 2026-12-22 the pages live on Sam's personal site, in the `globetime/` folder of the
`srbobo/SamBobo.com` repo (Netlify publishes it from `main`):

- https://www.sambobo.com/globetime/ (overview)
- https://www.sambobo.com/globetime/support.html (also the Globe Time note in the site's Lab section)
- https://www.sambobo.com/globetime/privacy.html

They load nothing from other sites: no cookies, fonts, scripts, or the site's analytics. "Sam Bobo" in
each footer links back to sambobo.com. Edit the pages in that repo; `site/` here is the older copy that
`make site` still publishes to https://srbobo.github.io/GlobeTimeApp/, kept live because builds 1–4
link there. The app's Settings links come from `AppLinks` in `GlobeTime/App/ParentalGate.swift`
(sambobo.com from build 5 on). Use the `www.` address: the bare domain redirects to it.

---

## What changed in the app for this submission (branch `feature/app-store-prep`)

- **Parental gate** in front of Settings (Kids Category rule), with unit and UI tests.
- **Privacy policy and Help links** in Settings › About, behind the gate (Guideline 5.1.1).
- **Privacy manifest** `PrivacyInfo.xcprivacy`: UserDefaults (CA92.1) and file timestamps (C617.1).
  Uploads without it are rejected.
- **`ITSAppUsesNonExemptEncryption = NO`**, so there's no export-compliance question on every
  upload.
- **App icon** re-rendered without an alpha channel. Same pixels; uploads with alpha are rejected.
- **12 facts reworded** to remove alcohol references (wine, rum, whiskey, pubs). Even infrequent
  references would rate the app 13+ and block the Kids Category.
- **iPhone Duo layout:** the Easier/Harder buttons drop their icons when the row is too narrow
  (`ViewThatFits`), and the header title shrinks instead of wrapping.
- **`make screenshots-duo`** and **`make store-art`**: the iPhone Duo screenshots and the header and
  search results art.
- **`make screenshots`**: regenerates all App Store screenshots with a 9:41 status bar, upright and
  with no alpha channel (`Scripts/flatten_png.swift`).
