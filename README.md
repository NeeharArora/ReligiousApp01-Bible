# Verse Cards (placeholder name)

A Flutter app for iPhone: swipeable Bible verse cards with an explanation on the back, a Home Screen
widget, and wallpapers. Android has not been started.

- `lib/` is the app. `ios/VerseWidget/` is the widget, written in Swift.
- `content/verses.txt` lists the cards by topic, and `content/notes.txt` holds our own notes. Run `tool/build_assets.py` after changing them.
- `downloads/` holds Bibles that people can download from Settings.

## Build

`flutter test` runs anywhere. GitHub Actions builds the iPhone app on a Mac when the
"iPhone app" workflow is started by hand, and keeps the unsigned `.ipa` with that run.

| Setting (`--dart-define`) | Meaning |
| --- | --- |
| `SIMULATED_SHOP=true` | Pretend purchases for testing. Never use it for an App Store build. |
| `BIBLE_HOST=https://…` | Folder that holds the downloadable Bibles. Empty turns downloads off. |

## Release

[docs/store/upload-guide.md](docs/store/upload-guide.md) has every step, and `docs/store/listing.md` has the App Store texts.

- `tool/set_identity.py` sets the real name and ids. Run it once, before the first upload.
- "Send to App Store Connect" signs and uploads the app. It leaves the study notes out unless their owners have agreed.
- `tool/build_site.py` makes the public privacy and support pages.

## Sources

Study notes: Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale Open Study Notes
© 2023 Tyndale House Publishers, CC BY-SA 4.0. Our notes are based on Matthew Henry's Concise
Commentary (public domain). Bible texts are from eBible.org.
