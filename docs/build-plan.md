# Build plan: swipe-up verse reader (version 1.1.0)

Approved design: `docs/design/preview.html` (layout, sizes, wording) and `docs/design/new-screens.png`.
iPhone only. Flutter's `package:material_ui` widgets, no new state library.

## What people get
1. The app opens on a full-screen verse. Swipe up or down: next or previous verse, one per swipe. No card to turn over.
2. Each page: color panel with the verse on top; topic, save and share on the seam; reference, explanation and Bible name below; a colored bar at the bottom opens that chapter with the verse marked.
3. Topic tabs on top: Menu, For you, then the ten topics. Swipe left or right, or tap a tab, to change topic. Works from any verse, and each topic keeps its place.
4. Menu page: Bible, Widget, Wallpapers, Colors, Settings; saved verses; all topics.
5. Free: ten verses from the first day (one per topic) and one more every day. They stay free for good, also after the trial. The chapter around a free verse is free, and so are saving, sharing and choosing the Bible and colors.
6. After the last free verse, in every tab: the offer page. The free 7-day Trial (Apple's item, confirmed by the person) or $9.99 once opens all 300 verses, both complete Bibles, the widget options and wallpapers. When the trial ends, the app goes back to the free verses. Nothing locks completely.
7. The widget: before the trial and after it, the newest free verse of the day; with full access, the person's choices. It never mentions buying.
8. A missing price says in plain words what to do, reloads by itself when the app returns, and never blocks the free verses.
9. App Store rule 3.1.1: before the trial starts, its length, what closes afterwards and the price are on screen. Rule 4.4: nothing for sale in the widget.

## Shared contract (on main, both sides build on it)
- `AppState`: `feed(topic)`, `canOpen(verse)`, `canReadChapter(book, chapter)`, `dailyVerse`, `freeCount`, `lookOf(verse, topic:)`, `isSaved/toggleSaved`, `saved`.
- `Verse.freeRank` and `free` in the widget's `verses.json`: the order in which verses open.
- `OfferPage({topic})` in `unlock_screen.dart`: the last page of each feed. `UnlockScreen`: the same offer with a back button.
- `VerseScreen(verse:)` in `verse_screen.dart`: one verse on a screen of its own. `BibleScreen(book:, chapter:, verse:)`.

## Agent 1: what people swipe (files only it changes)
`lib/main.dart`, `lib/src/app.dart`, `lib/src/ui/{home_screen,feed_screen,verse_page,verse_card,verse_screen,menu_screen,saved_screen,card_theme,modules}.dart`, `pubspec.yaml`, `pubspec.lock`, `ios/Podfile*`, `ios/Runner/*`, `test/screens_test.dart`, `test/shots/`, `integration_test/`, `tool/take_pictures.sh`, `tool/frame_pictures.py`.
1. Feed, tabs, verse page, menu, share sheet. 2. VerseScreen in the new look; remove the flip card and home screen. 3. Text sizes up to the largest, small phones, dark mode, VoiceOver, reduced motion. 4. Tests and pictures. 5. Simulator pictures for the App Store.

## Agent 2: what is open and the rest (files only it changes)
`lib/src/app_state.dart`, `lib/src/contact.dart`, `lib/src/data/*`, `lib/src/services/*`, `lib/src/ui/{unlock_screen,bible_screen,bible_list,settings_screen,wallpaper_screen,widget_guide_screen,help_screen}.dart`, `ios/VerseWidget/*`, `assets/`, `content/`, `tool/` (the rest), `docs/` (texts), `README.md`, `test/support.dart`, `test/logic_test.dart`, `test/access_test.dart` (new).
1. Free-verse rules with tests. 2. Offer page, UnlockScreen, price problems. 3. Gates in the Bible, wallpapers and widget options. 4. Widget. 5. Texts everywhere that still say "locks", "cards" or "turn over"; privacy text. 6. App Store texts.

## Joining
Each agent commits on its own branch. The lead merges, runs all tests, looks at every screen, then the Mac build and TestFlight.
