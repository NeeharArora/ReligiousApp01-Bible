import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:verse_app/src/app.dart';
import 'package:verse_app/src/data/bible.dart';
import 'package:verse_app/src/ui/card_theme.dart';
import 'package:verse_app/src/ui/help_screen.dart';
import 'package:verse_app/src/ui/modules.dart';
import 'package:verse_app/src/ui/verse_card.dart';
import 'package:verse_app/src/ui/wallpaper_screen.dart';

import 'support.dart';

/// Run with `--update-goldens` to refresh the pictures in test/shots.
Future<void> shot(WidgetTester tester, String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));

Future<TestApp> open(
  WidgetTester tester, {
  Map<String, Object> saved = const {},
  Size size = const Size(393, 852),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 118, bottom: 68);
  addTearDown(tester.view.reset);
  final app = (await tester.runAsync(() => makeApp(saved: saved)))!;
  await tester.pumpWidget(VerseApp(state: app.state));
  await tester.pumpAndSettle();
  return app;
}

Map<String, Object> get trial => {'trial_started_at': startedToday};

void main() {
  setUpAll(() async {
    // Only for readable pictures; the phone uses its own system font.
    final cache = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts';
    Future<void> sdkFont(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        final data = File('$cache/material_fonts/$f').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(data)));
      }
      await loader.load();
    }

    await sdkFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
    await sdkFont('Roboto', [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
    ]);
  });
  setUp(() => now = DateTime(2026, 12, 25, 9));

  testWidgets('first launch: a verse at once, the trial only when wanted', (
    tester,
  ) async {
    final app = await open(tester);
    expect(find.text("Today's verse"), findsOne);
    expect(find.text('Everything is free for 7 days'), findsOne);
    await shot(tester, '01_first_launch');
    await tester.tap(find.byKey(ValueKey(app.state.dailyVerse.id)));
    await tester.pumpAndSettle();
    expect(find.text(app.state.dailyVerse.note), findsOne);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    await shot(tester, '01_offer_card');
    await tester.tap(find.text('See how it works'));
    await tester.pumpAndSettle();
    await shot(tester, '01_trial');
    // App Store rule 3.1.1: length, what locks and the price come first.
    expect(find.text('Free for 7 days'), findsOne);
    expect(find.textContaining('the whole app locks'), findsOne);
    expect(find.textContaining('you pay Test price once'), findsOne);
    expect(app.state.access.isOpen, isFalse);

    await tester.tap(find.text('Start the 7-day Trial'));
    await tester.pumpAndSettle();
    expect(find.text('Verses'), findsOne);
    expect(find.text('7 free days left'), findsOne);
  });

  testWidgets('the Bible can be chosen before the trial', (tester) async {
    final app = await open(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Berean Standard Bible'));
    for (var i = 0; i < 50 && app.state.bible.id != 'bsb'; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(app.state.bible.id, 'bsb');
    await tester.tap(find.text('Stained glass'));
    await tester.pumpAndSettle();
    expect(find.text('Start the 7-day Trial'), findsOne);
  });

  testWidgets('cards swipe both ways and turn over', (tester) async {
    final app = await open(tester, saved: trial);
    final deck = app.state.deck;
    await shot(tester, '03_card_front');

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text(deck[1].reference).hitTestable(), findsOne);
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey(deck[0].id)));
    await tester.pumpAndSettle();
    expect(find.text(deck[0].note), findsOne);
    await shot(tester, '04_card_back');

    await tester.tap(find.byKey(ValueKey(deck[0].id)));
    await tester.pumpAndSettle();
    expect(find.text(deck[0].note), findsNothing);
  });

  testWidgets('a topic narrows the cards', (tester) async {
    final app = await open(tester, saved: trial);
    await tester.tap(find.text('Peace'));
    await tester.pumpAndSettle();
    expect(app.state.deck, hasLength(30));
    expect(app.state.deck.every((v) => v.topic == 'peace'), isTrue);
  });

  testWidgets('after 7 days the app locks until it is bought', (tester) async {
    final app = await open(tester, saved: trial);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    now = now.add(const Duration(days: 7));
    app.state.access.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Your 7 free days are over'), findsOne);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Verses'), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    await shot(tester, '05_locked');

    await tester.tap(find.text('Buy once for Test price'));
    await tester.pumpAndSettle();
    expect(find.text('Verses'), findsOne);
    expect(find.textContaining('free days left'), findsNothing);
  });

  testWidgets('the app can be bought before the free days end', (tester) async {
    await open(tester, saved: trial);
    await tester.tap(find.text('7 free days left'));
    await tester.pumpAndSettle();
    await shot(tester, '02_buy');
    await tester.tap(find.text('Buy once for Test price'));
    await tester.pumpAndSettle();
    expect(find.text('Everything is unlocked'), findsOne);
  });

  testWidgets('tapping the widget opens that verse', (tester) async {
    final app = await open(tester, saved: {...trial, 'topic': 'peace'});
    app.widgets.opened.add('PSA-23-1');
    await tester.pumpAndSettle();
    expect(find.text('Psalm 23:1').hitTestable(), findsOne);
  });

  testWidgets('a whole Bible can be read, chapter by chapter', (tester) async {
    final app = await open(tester, saved: trial);
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    expect(find.text('John 1'), findsOne);
    await shot(tester, '11_bible');
    await tester.tap(find.text('Luke 24'));
    await tester.pumpAndSettle();
    expect(find.text('Luke 24'), findsOne);

    await tester.tap(find.text('Luke 24'));
    await tester.pumpAndSettle();
    await shot(tester, '12_books');
    await tester.tap(find.text('Old Testament'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Psalms'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Psalms'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('3'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.text('Psalm 3'), findsOne);
    expect(find.textContaining('when he fled from Absalom'), findsOne);
    expect(app.state.readingPlace, (book: 'PSA', chapter: 3));
  });

  testWidgets('poetry is set in lines', (tester) async {
    final app = await open(tester, saved: {...trial, 'reading': 'PSA-24'});
    await tester.runAsync(() => app.state.setBible(bibleInfo('bsb')));
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    await shot(tester, '15_poetry');
    final selah = find.text('Selah').first;
    await tester.ensureVisible(selah);
    await tester.pumpAndSettle();
    expect(tester.getTopRight(selah).dx, greaterThan(340));
    await tester.runAsync(() => app.state.setBible(bibleInfo('web')));
    await tester.pumpAndSettle();
    await shot(tester, '16_poetry_web');
    // The largest text size must still fit.
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await shot(tester, '17_poetry_largest_text');
    expect(tester.takeException(), isNull);
  });

  testWidgets('verses are saved from a chapter and from a card', (
    tester,
  ) async {
    final app = await open(tester, saved: {...trial, 'reading': 'JHN-3'});
    final daily = app.state.dailyVerse;
    await tester.tap(find.byTooltip('Save verse').first);
    await tester.pumpAndSettle();
    expect(app.state.isSaved(daily.id), isTrue);

    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('only born Son').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('so loved the world'));
    await tester.pumpAndSettle();
    expect(find.text('Open the card and explanation'), findsOne);
    await shot(tester, '13_verse_actions');
    await tester.tap(find.text('Save verse'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('John 3:16'), findsOne);
    expect(find.text(daily.reference), findsOne);
    await shot(tester, '14_saved');
    await tester.tap(find.byTooltip('Remove from saved').first);
    await tester.pumpAndSettle();
    expect(app.state.isSaved('JHN-3-16'), isFalse);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('John 3:16'));
    await tester.pumpAndSettle();
    expect(find.text('John 3'), findsOne);
    expect(find.textContaining('so loved the world').hitTestable(), findsOne);
  });

  testWidgets('reading and saving wait for the trial', (tester) async {
    await open(tester);
    expect(find.byTooltip('Save verse'), findsNothing);
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    expect(find.text('Start the 7-day Trial'), findsOne);
  });

  testWidgets('settings, guide and wallpapers', (tester) async {
    await open(tester, saved: {...trial, 'theme': 'blue'});
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await shot(tester, '06_settings');
    await tester.scrollUntilVisible(find.text('Add the verse widget'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add the verse widget'));
    await tester.pumpAndSettle();
    await shot(tester, '07_widget_guide');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallpapers'));
    await tester.pumpAndSettle();
    await shot(tester, '08_wallpapers');
    await tester.tap(find.text('Halo'));
    await tester.tap(find.bySemanticsLabel('Gold'));
    await tester.pumpAndSettle();
    await shot(tester, '09_wallpaper_choices');
  });

  testWidgets('a palette or a single color changes the cards', (tester) async {
    final app = await open(tester, saved: trial);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Stained glass'));
    await tester.tap(find.text('Stained glass'));
    await tester.pumpAndSettle();
    expect(app.state.color, 'glass');
    expect(app.widgets.published.last.theme, 'glass');
    await tester.scrollUntilVisible(find.bySemanticsLabel('Rose'), 200);
    await tester.ensureVisible(find.bySemanticsLabel('Rose'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Rose'));
    await tester.pumpAndSettle();
    expect(app.state.lookOf(app.state.deck.first).theme.id, 'rose');
    expect(find.textContaining('Rose, for'), findsOne);
  });

  testWidgets('all ten colors', (tester) async {
    final app = await open(tester, saved: trial, size: const Size(1700, 1100));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        home: Material(
          child: GridView.count(
            padding: const EdgeInsets.all(20),
            crossAxisCount: 5,
            mainAxisSpacing: 20,
            crossAxisSpacing: 20,
            childAspectRatio: .62,
            children: [
              for (final (i, t) in verseCardThemes.indexed)
                VerseCard(
                  verse: app.state.verses[i],
                  text: app.state.textOf(app.state.verses[i]).text,
                  source: app.state.bible,
                  theme: t,
                  motif: Motif.values[i % 3],
                ),
            ],
          ),
        ),
      ),
    );
    await shot(tester, '10_colors');
  });

  testWidgets('screens fit a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final app = await open(tester, saved: trial, size: const Size(375, 667));
    await tester.tap(find.byKey(ValueKey(app.state.deck[0].id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('John 1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the largest text sizes still fit', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, saved: trial, size: const Size(375, 667));
    await tester.tap(find.text('Wallpapers'));
    await tester.pumpAndSettle();
    showModalBottomSheet<void>(
      context: tester.element(find.byType(WallpaperScreen)),
      isScrollControlled: true,
      builder: (_) => const WallpaperSteps(),
    ).ignore();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(WallpaperSteps), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the app locks on time while it stays open', (tester) async {
    await open(tester, saved: trial);
    now = now.add(const Duration(days: 7));
    await tester.pump(const Duration(days: 7));
    await tester.pumpAndSettle();
    expect(find.text('Your 7 free days are over'), findsOne);
  });

  testWidgets('help shows the address and both pages', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HelpScreen(email: 'help@app.test', website: 'https://app.test/'),
      ),
    );
    expect(find.text('help@app.test'), findsOne);
    expect(find.text('Common questions'), findsOne);
    expect(find.text('Privacy policy'), findsOne);
  });

  testWidgets('a wallpaper is drawn at full phone resolution', (tester) async {
    final bytes = await tester.runAsync(
      () => renderWallpaper(
        WallpaperPainter(
          theme: verseCardThemes[2],
          motif: Motif.cross,
          text: 'Be still.',
          reference: 'Psalm 46:10',
        ),
        const Size(1179, 2556),
      ),
    );
    final header = ByteData.sublistView(bytes!, 16, 24);
    expect((header.getUint32(0), header.getUint32(4)), (1179, 2556));
  });
}
