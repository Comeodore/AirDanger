# Air Danger for iOS

SwiftUI app (iOS 17.2+, iPhone and iPad, Ukrainian and English) that warns about ballistic threats to Kyiv.
Its own server (separate repository, `../AirDanger-api`) reads Telegram channels, decides what is a threat and
sends the pushes; the app registers the device and shows the feed of alerts and a Live Activity.

## Architecture

- **State.** `AppModel.shared` holds all state and logic; views read it from the environment. The server,
  notifications, background time and pauses are injected and stubbed in tests; ActivityKit is called directly.
- **Device sync.** Push registration starts only after onboarding. `syncDevice()` sends one request at a time,
  each with every preference and both Live Activity tokens. Unsent changes survive a relaunch (`prefsDirty`)
  and are retried every 30 s in the foreground. A new preference goes into `DeviceRegistration`, `DevicePrefs`,
  `registrationBody` and the server.
- **Critical alerts.** The app reports the iOS permission, the sound and the volume; the server builds the
  push from them. The slider moves `criticalVolume`, only `commitCriticalVolume()` stores and sends it.
- **Feed.** The server orders alerts by `(ts, id)`; ids alone are not in time order. A push arrives before its
  alert is stored, so `refreshAfterPush` asks again. Attacks and the threat status are derived on the device.
  Use `effectiveVerdict` (after human review), not `verdict`.
- **Live Activity.** The server starts, updates and ends it by push. The app itself only ends activities: all
  of them while notifications are muted, otherwise those silent for longer than `ThreatStatus.signalLifetime`.
- **Widget target.** Folders are synchronized groups: new files join their target by themselves. The widget
  has its own string catalog and compiles four files of the app; to share another, add it to the widget's
  Sources phase in `project.pbxproj`.
- **Fixtures.** Any `-fixture…` launch argument of a Debug build replaces the server and the stored settings
  with sample data (values in `DebugFixtures.swift`); a misspelled one crashes on purpose. Without one, a Debug
  build calls the production server, which rejects its sandbox push token: check real pushes on TestFlight.

These must match the server, so change both sides together:

- Sound files (`AlertSound.choices`). `silent.caf` is named only by the server; it is not unused.
- `ThreatActivityAttributes`: type name, field names, `state` and `severity` values. New fields are optional.
- `TestPushText`: the server sends these catalog keys byte for byte.
- `Verdict` raw values, the `ts` and `test` keys of a push, the 30 minutes of `signalLifetime`.
- New feed fields are optional and open-ended values are strings: one undecodable row loses the whole feed.

## Commands

```sh
# Tests, on a simulator created for the task (the newest installed runtime)
UDID=$(xcrun simctl create "AirDanger tests" "iPhone 17")
xcodebuild test -project "Air Danger.xcodeproj" -scheme "Air Danger" -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath <scratch>/dd

# The app on sample data, on the same simulator (boot it first if the tests did not)
xcrun simctl install $UDID <scratch>/dd/Build/Products/Debug-iphonesimulator/AirDanger.app
xcrun simctl launch $UDID comeodore.airdanger -fixture launch -AppleLanguages "(uk)"

# TestFlight: upload a build; or only send an uploaded one to the external groups
fastlane beta changelog:"What to test" --env appstore
fastlane external build:<number> --env appstore
```

- Tests run inside the app and call the production server if it was onboarded there without fixtures: use a
  fresh simulator.
- Before `beta`, raise `CURRENT_PROJECT_VERSION` in all six places of `project.pbxproj`. The build goes to
  external testers too; without `changelog` they read the subject of the last commit.
- The lanes need the git-ignored `fastlane/.env.appstore`. Never print or commit it.

## Conventions

- UI text is `tr("…")` with the Ukrainian text as the key; fill in `uk` and `en` in the catalog. A bare
  `Text("…")` breaks the language rule: English if it is the phone's first language, otherwise Ukrainian.
- Times and days go through `KyivTime`: the Kyiv time zone, not the phone's.
- In the app, take a verdict's symbol, color and name from `ThreatLevel`.
- Animate with `.motion(_:value:)` and the `Motion` presets, which respect Reduce Motion.
- Every `#available` lives in `View+Compat.swift`.
- Stored `UserDefaults` keys are in use on testers' phones: do not rename them.
- Tests that create an `AppModel` are `async`; otherwise older iOS runtimes crash when it is freed.
- Comments are rare: only what a reader must know and the code cannot say (a reason that is not obvious, a
  contract with the server, a workaround). None that retells the code, marks a section or tells history.

## Owner's rules

- The owner likes the existing look: a redesign is quiet polish of it, never a new layout. Show design changes
  as mockups next to the current look and let the owner pick before building.
- Keep the compact type (`.subheadline`, `.caption`), the density, icons in uniform small tinted rounded tiles,
  inset-grouped cards and the tab bar (Threats, Settings).
- A tab's first screen shows its title with `tabTitle`: bold at the leading edge of the navigation bar, and none
  on a wide iPad, whose top tab bar already names it. Pushed screens keep the centered inline title.
- Ask before adding information a screen does not show. Nothing redundant, nothing hidden behind a tap.
- A tap on a feed row opens Telegram, a long press opens the report menu.
- The Live Activity stays minimal: the level badge, the message and one summary line (the signal count and the
  first signal's time, then how long it lasted). Add nothing to it.
- Support the standard text size only; do no work on larger Dynamic Type sizes.
- Sentence case everywhere in both languages ("Critical alerts"); proper nouns keep their capitals.
- Several sessions share this Mac. Never attach to, install on, launch on or shut down a simulator this session
  did not create. Name yours `AirDanger <role>`, pass explicit UDIDs (never `booted` or `all`), delete them after.

## How we work

- This file is the project's only documentation and says how things are. Nothing in it is final: any line can
  change after research into current best practice and the owner's agreement. Rewrite a changed decision in
  place as if it had always been so: no changelog, no dates, no "previously".
- Keep no other docs, plans, notes or memory files, and no project agents or skills. Durable knowledge goes
  here in few words; the rest is the code.
- Work through subagents with a clean context. The main session (the latest Fable, high effort) plans, briefs,
  reviews and integrates; subagents (the latest Opus, xhigh effort) research and implement. A brief stands on
  its own: the goal, the files, the limits, what done looks like.
- One commit per feature, holding all of it: code, tests, texts, the build number. Split it into two or three
  only when that makes the structure clearer. No fix-up, review or work-in-progress commits on `main`: fold
  them into the feature's commit first.
- When the owner agrees a feature is done: commit, push to `main`, upload to TestFlight.
