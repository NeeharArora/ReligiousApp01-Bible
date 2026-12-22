# Verse Cards (placeholder name)

A Flutter app for iPhone: swipeable Bible verse cards with an explanation on the back, a Home Screen
widget, and wallpapers. Android has not been started.

- `lib/` is the app. `ios/VerseWidget/` is the widget, written in Swift.
- `content/notes.txt` holds our own notes. Run `tool/build_assets.py` after changing them.
- `downloads/` holds Bibles that people can download from Settings.

## Build

`flutter test` runs anywhere. GitHub Actions builds the iPhone app on a Mac when the
"iPhone app" workflow is started by hand, and keeps the unsigned `.ipa` with that run.

| Setting (`--dart-define`) | Meaning |
| --- | --- |
| `SIMULATED_SHOP=true` | Pretend purchases for testing. Never use it for an App Store build. |
| `BIBLE_HOST=https://…` | Folder that holds the downloadable Bibles. Empty turns downloads off. |

## Before release

- Replace the placeholder name, `com.example` ids and the `group.com.example.verseApp` App Group.
- Create `trial_7day` (free, named "7-day Trial") and `full_unlock` in App Store Connect, both non-consumable.
- Publish `docs/privacy-policy.md` with a contact address, and enter its link in App Store Connect.
- Get Tyndale's written agreement that the study notes may ship in an App Store app.
- Have the notes in `content/notes.txt` reviewed.

## Sources

Study notes: Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale Open Study Notes
© 2023 Tyndale House Publishers, CC BY-SA 4.0. Our notes are based on Matthew Henry's Concise
Commentary (public domain). Bible texts are from eBible.org.
