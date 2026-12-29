# Daily Bible 4u

A Flutter app for iPhone: full-screen Bible verses with an explanation to swipe through, both Bibles
they come from, a Home Screen widget, and wallpapers. Android has not been started.

Everything is free. The only purchase is an optional tip, `coffee`, which unlocks nothing
(`lib/src/services/coffee.dart`). Versions before 1.5.0 sold a subscription, `premium_monthly`.

- `lib/` is the app. `ios/VerseWidget/` is the widget, written in Swift.
- `content/verses.txt` lists the verses by topic, and `content/notes.txt` holds our own notes. Run `tool/build_assets.py` after changing them.
- `downloads/` holds Bibles that people can download from Settings.

## Build

`flutter test` runs anywhere. GitHub Actions builds the iPhone app on a Mac when the
"iPhone app" workflow is started by hand, and keeps the unsigned `.ipa` with that run.

| Setting (`--dart-define`) | Meaning |
| --- | --- |
| `SIMULATED_SHOP=true` | Pretend purchases for testing. Never use it for an App Store build. |
| `BIBLE_HOST=https://…` | Folder that holds the downloadable Bibles. Empty turns downloads off. |

## Release

The [App Store launch kit](https://claude.ai/artifact/4TL1eKTfZ9BHVmo9j8uoA1) has every step. The App Store texts are in `docs/app-store-texts.md`.

- "Send to App Store Connect" signs and uploads the app. It leaves the study notes out unless their owners have agreed.
- `tool/build_site.py` makes the public privacy and support pages.

## Sources and rights

Study notes (`content/gathered.json`, `assets/verses.json`): Aquifer Open Study Notes © 2026 Mission
Mutual, adapted from Tyndale Open Study Notes © 2023 Tyndale House Publishers, licensed under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Changed here: only the notes for the
chosen verses are kept, without formatting and links. The App Store version leaves them out.

`content/passages` holds our note for every passage, and `content/left_out.txt` lists the verses that are
kept off the cards (X) or out of the widgets (W). `tool/build_assets.py` turns both into the app's files.

Our own notes are based on Matthew Henry's Concise Commentary (public domain). The World English
Bible is from eBible.org and the Berean Standard Bible from bereanbible.com/bsb.txt, both public domain.

The app's code, own notes and design may be read here, but no license to reuse them is given.
