import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/src/app.dart';
import 'package:verse_app/src/data/bible.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/ui/bible_screen.dart';
import 'package:verse_app/src/ui/card_theme.dart';
import 'package:verse_app/src/ui/colors_screen.dart';
import 'package:verse_app/src/ui/help_screen.dart';
import 'package:verse_app/src/ui/menu_screen.dart';
import 'package:verse_app/src/ui/modules.dart';
import 'package:verse_app/src/ui/settings_screen.dart';
import 'package:verse_app/src/ui/swipe_arrow.dart';
import 'package:verse_app/src/ui/unlock_screen.dart';
import 'package:verse_app/src/ui/verse_page.dart';
import 'package:verse_app/src/ui/verse_screen.dart';
import 'package:verse_app/src/ui/wallpaper_screen.dart';
import 'package:verse_app/src/ui/widget_guide_screen.dart';
import 'package:verse_app/src/ui/widget_interval_screen.dart';

import 'support.dart';

/// A test that runs as on an iPhone.
void phoneTest(String name, WidgetTesterCallback test) => testWidgets(
  name,
  test,
  variant: TargetPlatformVariant.only(TargetPlatform.iOS),
);

/// Run with `--update-goldens` to refresh the pictures in test/shots.
Future<void> shot(WidgetTester tester, String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));

/// Opens the app. With [settles] off, at its very first picture.
Future<TestApp> open(
  WidgetTester tester, {
  bool settles = true,
  Map<String, Object> saved = const {},
  Size size = const Size(393, 852),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  // Small iPhones have a Home button and no notch.
  tester.view.padding = size.height < 700
      ? const FakeViewPadding(top: 40)
      : const FakeViewPadding(top: 118, bottom: 68);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  final app = (await tester.runAsync(() => makeApp(saved: saved)))!;
  await tester.pumpWidget(VerseApp(state: app.state));
  if (settles) await tester.pumpAndSettle();
  return app;
}

Map<String, Object> get bought =>
    subscribedUntil(now.add(const Duration(days: 30)));

/// The verse on the page that is on screen.
Verse onScreen(WidgetTester tester) => tester
    .widget<VersePage>(
      find.byType(VersePage).hitTestable(at: Alignment.topCenter).first,
    )
    .verse;

Future<void> swipe(WidgetTester tester, Offset by) async {
  await tester.flingFrom(
    Offset(
      180,
      by.dy < 0
          ? 480
          : by.dy > 0
          ? 300
          : 400,
    ),
    by,
    1200,
  );
  await tester.pumpAndSettle();
}

const up = Offset(0, -200), down = Offset(0, 200);

Future<void> goToTab(WidgetTester tester, String label) async {
  final tab = find.widgetWithText(Tab, label);
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// Opens one of the screens in the menu.
Future<void> openFromMenu(WidgetTester tester, String label) async {
  await goToTab(tester, 'Menu');
  await tester.tap(find.text(label).hitTestable());
  await tester.pumpAndSettle();
}

Map<String, Object> get trial => subscribedUntil(
  now.add(const Duration(days: 7)),
  isTrial: true,
  willRenew: false,
);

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
    for (final family in ['CupertinoSystemText', 'CupertinoSystemDisplay']) {
      await sdkFont(family, [
        'Roboto-Regular.ttf',
        'Roboto-Medium.ttf',
        'Roboto-Bold.ttf',
      ]);
    }
  });
  setUp(() => now = DateTime(2026, 12, 25, 9));

  phoneTest('one swipe, one verse, up and down', (tester) async {
    final app = await open(tester);
    final feed = app.state.feed(allTopics);
    expect(onScreen(tester), feed[0]);
    await shot(tester, '01_first_verse');

    await swipe(tester, up);
    expect(onScreen(tester), feed[1]);
    await shot(tester, '02_next_verse');
    await swipe(tester, up);
    expect(onScreen(tester), feed[2]);
    await swipe(tester, down);
    expect(onScreen(tester), feed[1]);
  });

  final onUp = find.text('Swipe up for the next verse').hitTestable();
  final onBoth = find.text('Swipe up or down').hitTestable();
  final arrow = find.byType(SwipeArrow).hitTestable();
  const calm = FakeAccessibilityFeatures(reduceMotion: true);
  const learned = {SwipeLessons.turnsKey: SwipeLessons.enough};

  /// Swipes once, and waits only until the page has settled.
  Future<void> turn(WidgetTester tester, Offset by) async {
    await tester.flingFrom(Offset(180, by.dy < 0 ? 480 : 300), by, 1200);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  phoneTest('the arrow teaches swiping, then turns quiet', (tester) async {
    final app = await open(tester);
    final feed = app.state.feed(allTopics);
    // It comes back for as long as nobody has swiped.
    expect(onUp, findsOne);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    await turn(tester, up);
    expect(onScreen(tester), feed[1]);
    expect(onBoth, findsOne);
    await shot(tester, '22_arrow_up_or_down');
    // The words last only a moment, and the arrow stays.
    await tester.pumpAndSettle();
    expect(onBoth, findsNothing);
    expect(arrow, findsOne);
    // By now it is known that this works, but the first verse says it again.
    await turn(tester, down);
    expect(onUp, findsOne);
    await turn(tester, up);
    expect(onBoth, findsNothing);
    await turn(tester, down);
    expect(onUp, findsNothing);
    expect(arrow, findsOne);
  });

  phoneTest('a tap on the arrow turns the page', (tester) async {
    final app = await open(tester);
    final feed = app.state.feed(allTopics);
    await tester.tap(onUp);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(onScreen(tester), feed[1]);
    // One arrow for each way.
    await tester.tapAt(tester.getCenter(onBoth) + const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[0]);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[2]);
  });

  phoneTest('the words return for someone who rests', (tester) async {
    await open(tester, saved: learned, settles: false);
    await tester.pump(const Duration(seconds: 1));
    expect(onUp, findsNothing);
    expect(arrow, findsOne);
    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(onUp, findsOne);
    // Once in each opening is enough.
    await turn(tester, up);
    expect(onBoth, findsNothing);
    await turn(tester, down);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(onUp, findsNothing);
  });

  phoneTest('the arrow points only where a page follows', (tester) async {
    final app = await open(tester);
    await goToTab(tester, 'Hope');
    expect(find.text('Swipe up for more').hitTestable(), findsOne);
    await turn(tester, up);
    expect(find.byType(OfferPage).hitTestable(), findsOne);
    expect(onBoth, findsNothing);
    expect(tester.widget<SwipeArrow>(arrow).onNext, isNull);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(onScreen(tester), app.state.feed('hope').last);
  });

  double pageTop(WidgetTester tester) =>
      tester.getTopLeft(find.byType(VersePage).first).dy;

  phoneTest('the first page lifts once, until it is touched', (tester) async {
    await open(tester, settles: false);
    await tester.pump(const Duration(milliseconds: 100));
    final top = pageTop(tester);
    Future<double> highest() async {
      var highest = top;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        highest = pageTop(tester) < highest ? pageTop(tester) : highest;
      }
      return top - highest;
    }

    expect(await highest(), closeTo(56, 3));
    expect(pageTop(tester), top);

    // Not on the next opening.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SwipeLessons.nudgedKey), isTrue);
    await tester.pumpWidget(const SizedBox());
    await open(tester, saved: {SwipeLessons.nudgedKey: true}, settles: false);
    expect(await highest(), 0);

    // A touch before it keeps the page where it is, and one during it lets
    // the page settle.
    await tester.pumpWidget(const SizedBox());
    await open(tester, settles: false);
    await tester.tapAt(const Offset(200, 300));
    expect(await highest(), 0);
    await tester.pumpWidget(const SizedBox());
    await open(tester, settles: false);
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(pageTop(tester), lessThan(top - 10));
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(pageTop(tester), top);
  });

  phoneTest('the arrow rests in the background and under screens', (
    tester,
  ) async {
    await open(tester);
    void lifecycle(List<AppLifecycleState> all) =>
        all.forEach(tester.binding.handleAppLifecycleStateChanged);
    lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    await tester.pump(const Duration(seconds: 20));
    lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap to read more').hitTestable());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isFalse);
  });

  phoneTest('with reduced motion the arrow keeps still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = calm;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, settles: false);
    await tester.pump(const Duration(milliseconds: 100));
    final top = pageTop(tester);
    await tester.pumpAndSettle();
    expect(onUp, findsOne);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
      expect(pageTop(tester), top);
    }
    await turn(tester, up);
    expect(onBoth, findsOne);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(onBoth, findsNothing);
  });

  phoneTest('quick swipes turn one page each', (tester) async {
    final app = await open(tester, saved: bought);
    final feed = app.state.feed(allTopics);
    for (final (by, page) in [(-60.0, 6), (120.0, 0), (-350.0, 6)]) {
      for (var i = 0; i < 6; i++) {
        await tester.flingFrom(const Offset(180, 450), Offset(0, by), 2500);
        for (var frame = 0; frame < 6; frame++) {
          await tester.pump(const Duration(milliseconds: 8));
        }
      }
      await tester.pumpAndSettle();
      expect(feed.indexOf(onScreen(tester)), page, reason: '$by');
    }

    // A long swipe is still one page, and turning back halfway is none.
    await tester.flingFrom(const Offset(180, 830), const Offset(0, -720), 8000);
    await tester.pumpAndSettle();
    expect(feed.indexOf(onScreen(tester)), 7);
    final finger = await tester.startGesture(const Offset(180, 600));
    for (final (i, by) in [-40.0, -160.0, 20.0, 20.0, 20.0, 20.0].indexed) {
      await finger.moveBy(
        Offset(0, by),
        timeStamp: Duration(milliseconds: 10 * i),
      );
    }
    await finger.up(timeStamp: const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(feed.indexOf(onScreen(tester)), 7);
  });

  phoneTest('a swipe to the side changes the topic', (tester) async {
    final app = await open(tester, saved: bought);
    await swipe(tester, const Offset(-250, 0));
    final peace = app.state.feed('peace');
    expect(onScreen(tester), peace[0]);
    await swipe(tester, up);
    await swipe(tester, up);
    expect(onScreen(tester), peace[2]);

    // Every tab keeps its place, also after looking around far away.
    await goToTab(tester, 'Guidance');
    expect(onScreen(tester).topic, 'guidance');
    await shot(tester, '03_last_topic');
    await goToTab(tester, 'Peace');
    expect(onScreen(tester), peace[2]);
    await swipe(tester, const Offset(250, 0));
    expect(onScreen(tester), app.state.feed(allTopics)[0]);
    await swipe(tester, const Offset(250, 0));
    expect(find.byType(MenuPage).hitTestable(), findsOne);
  });

  phoneTest('saving and a new Bible keep the place', (tester) async {
    final app = await open(tester, saved: learned);
    final feed = app.state.feed(allTopics);
    await swipe(tester, up);
    await tester.tap(find.byTooltip('Save verse').hitTestable());
    await tester.pumpAndSettle();
    expect(app.state.isSaved(feed[1].id), isTrue);
    await shot(tester, '04_saved_message');
    expect(find.byTooltip('Remove from saved').hitTestable(), findsOne);
    // The message is not in the way of the next swipe.
    final message = find.text('Saved. Find it in the menu.');
    await tester.fling(message, up, 1200);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[2]);
    await tester.fling(message, down, 1200);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[1]);
    await tester.runAsync(() => app.state.setBible(bibleInfo('bsb')));
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[1]);
    expect(
      find.textContaining('Berean Standard Bible').hitTestable(),
      findsOne,
    );
  });

  phoneTest('the offer follows the last free verse', (tester) async {
    final app = await open(tester);
    for (var i = 0; i < 10; i++) {
      await swipe(tester, up);
    }
    expect(find.byType(OfferPage).hitTestable(), findsOne);
    expect(tester.widget<OfferPage>(find.byType(OfferPage)).topic, isNull);
    final offer = tester.getRect(find.byType(OfferPage));
    expect((offer.left, offer.right, offer.bottom), (0, 393, 852));
    await shot(tester, '19_offer');
    await swipe(tester, down);
    expect(onScreen(tester), app.state.feed(allTopics).last);

    await goToTab(tester, 'Hope');
    await swipe(tester, up);
    expect(
      tester.widget<OfferPage>(find.byType(OfferPage).hitTestable()).topic,
      'hope',
    );

    // Starting the trial opens everything and leads back to the feed.
    await tester.runAsync(() => app.access.buy());
    await tester.pumpAndSettle();
    expect(app.state.access.isOpen, isTrue);
    expect(onScreen(tester), app.state.feed(allTopics).first);
  });

  phoneTest('when the trial ends the free verses stay', (tester) async {
    final app = await open(tester, saved: trial);
    await openFromMenu(tester, 'Colors');
    now = now.add(const Duration(days: 7));
    await tester.pump(const Duration(days: 7, seconds: 1));
    await tester.pumpAndSettle();
    expect(app.state.access.isOpen, isFalse);
    expect(onScreen(tester), app.state.dailyVerse);
  });

  phoneTest('with everything open the verses never run out', (tester) async {
    final app = await open(tester, saved: bought);
    final feed = app.state.feed(allTopics);
    app.widgets.opened.add(feed.last.id);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed.last);
    await swipe(tester, up);
    expect(onScreen(tester), feed.first);
    await swipe(tester, up);
    expect(onScreen(tester), feed[1]);
  });

  phoneTest('a new free verse waits until the app returns', (tester) async {
    final app = await open(tester);
    final reading = app.state.feed(allTopics)[2];
    await swipe(tester, up);
    await swipe(tester, up);
    await goToTab(tester, 'Hope');
    await swipe(tester, up);
    await goToTab(tester, 'For you');
    now = DateTime(2026, 12, 26, 0, 5);
    await app.state.toggleSaved(reading.id);
    await tester.pumpAndSettle();
    expect(onScreen(tester), reading);

    void lifecycle(AppLifecycleState s) =>
        tester.binding.handleAppLifecycleStateChanged(s);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(app.state.freeCount, 11);
    final feed = app.state.feed(allTopics);
    expect(onScreen(tester), feed[0]);
    expect(feed[0].freeRank, 10);
    await swipe(tester, up);
    expect(onScreen(tester), feed[1]);
    await goToTab(tester, 'Hope');
    expect(find.byType(OfferPage).hitTestable(), findsOne);

    // Later on the same day nothing moves.
    await goToTab(tester, 'For you');
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[1]);
  });

  phoneTest('tapping the widget opens that verse', (tester) async {
    final app = await open(tester);
    await openFromMenu(tester, 'Colors');
    final feed = app.state.feed(allTopics);
    app.widgets.opened.add(feed[4].id);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[4]);
    await swipe(tester, down);
    expect(onScreen(tester), feed[3]);
    // A verse that is not open leaves the feed as it was.
    app.widgets.opened.add(
      app.state.verses.firstWhere((v) => v.freeRank == 200).id,
    );
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[3]);
    expect(tester.takeException(), isNull);
    // The app was left in the middle of a swipe to the side.
    await tester.flingFrom(const Offset(300, 400), const Offset(-200, 0), 1200);
    await tester.pump(const Duration(milliseconds: 16));
    app.widgets.opened.add(feed[5].id);
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[5]);
  });

  phoneTest('a new day begins under an open screen', (tester) async {
    final app = await open(tester);
    await goToTab(tester, 'Hope');
    await tester.tap(find.text('Tap to read more').hitTestable());
    await tester.pumpAndSettle();
    now = DateTime(2026, 12, 26, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(BibleScreen), findsOne);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(onScreen(tester), app.state.dailyVerse);
    expect(app.state.dailyVerse.freeRank, 10);
  });

  phoneTest('sharing sends the verse, its place and its Bible', (tester) async {
    MethodCall? shared;
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      shared = call;
      return 'dev.fluttercommunity.plus/share/success';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final app = await open(tester);
    final verse = onScreen(tester);
    await tester.tap(find.byTooltip('Share verse').hitTestable());
    await tester.pumpAndSettle();
    final sent = shared!.arguments as Map;
    expect(
      sent['text'],
      '${app.state.textOf(verse).text}\n\n'
      '${verse.reference}, World English Bible',
    );
    expect(sent['originWidth'], 44);
  });

  phoneTest('the bar opens the chapter at the verse', (tester) async {
    final app = await open(tester);
    final verse = onScreen(tester);
    await tester.tap(find.text('Tap to read more').hitTestable());
    await tester.pumpAndSettle();
    final bible = tester.widget<BibleScreen>(find.byType(BibleScreen));
    expect(
      (bible.book, bible.chapter, bible.verse),
      (verse.book, verse.chapter, verse.number),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(onScreen(tester), app.state.dailyVerse);
  });

  phoneTest('a study note opens with its credit', (tester) async {
    await open(tester);
    if (onScreen(tester).study == null) return; // Left out of release builds.
    await tester.tap(find.text('Study note').hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('License: CC BY-SA 4.0'), findsOne);
    await shot(tester, '05_study_note');
  });

  phoneTest('the menu sets how often the widgets change', (tester) async {
    final app = await open(tester);
    await goToTab(tester, 'Menu');
    expect(find.text('Every hour'), findsOne);
    await tester.tap(find.text('Widget verse changes'));
    await tester.pumpAndSettle();
    await shot(tester, '24_widget_interval');
    for (final (label, minutes) in [
      ('Every minute', 1),
      ('Every 5 minutes', 5),
      ('Every 15 minutes', 15),
      ('Every 30 minutes', 30),
      ('Once a day', wholeDay),
      ('Every hour', 60),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(app.widgets.published.last.interval, minutes);
    }
    await tester.tap(find.text('Your own time'));
    await tester.pumpAndSettle();
    // Two hours and one minute more than the hour that was chosen.
    final wheels = find.byType(CupertinoPicker);
    await tester.drag(wheels.first, const Offset(0, -64), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.drag(wheels.last, const Offset(0, -32), warnIfMissed: false);
    await tester.pumpAndSettle();
    await shot(tester, '25_widget_own_time');
    await tester.tap(find.text('Use this time'));
    await tester.pumpAndSettle();
    final own = app.state.widgetInterval;
    expect(own, greaterThan(60));
    expect(app.widgets.published.last.interval, own);
    expect(find.text(intervalName(own)), findsOne);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(intervalName(own)), findsOne);
  });

  phoneTest('the menu leads everywhere', (tester) async {
    final app = await open(tester, saved: {'reading': 'GEN-5'});
    await goToTab(tester, 'Menu');
    expect(find.textContaining('Tap the bookmark'), findsOne);
    await shot(tester, '06_menu');
    for (final (label, screen) in [
      ('Bible', BibleScreen),
      ('Widget', WidgetGuideScreen),
      ('Wallpapers', WallpaperScreen),
      ('Colors', ColorsScreen),
      ('Settings', SettingsScreen),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOne, reason: label);
      if (label == 'Bible') {
        // Genesis 5 is not free, so it opens around the first free verse.
        final bible = tester.widget<BibleScreen>(find.byType(BibleScreen));
        expect(app.state.canReadChapter(bible.book, bible.chapter), isTrue);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('trial')));
    await tester.pumpAndSettle();
    expect(find.byType(UnlockScreen), findsOne);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final wisdom = find.text('Wisdom').last;
    await tester.ensureVisible(wisdom);
    await tester.pumpAndSettle();
    await tester.tap(wisdom);
    await tester.pumpAndSettle();
    expect(onScreen(tester).topic, 'wisdom');
  });

  phoneTest('the menu during the trial, with saved verses', (tester) async {
    final app = await open(
      tester,
      saved: {
        ...trial,
        'saved': ['JHN-3-16', 'GEN-1-1', 'PHP-4-13', 'PSA-23-1'],
      },
    );
    await goToTab(tester, 'Menu');
    expect(find.textContaining('Free until'), findsOne);
    expect(find.text('John 3:16'), findsNothing);
    await shot(tester, '07_menu_trial');
    await tester.tap(find.text('Psalm 23:1'));
    await tester.pumpAndSettle();
    expect(find.byType(VerseScreen), findsOne);
    await shot(tester, '08_verse_screen');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('See all 4'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(MenuPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all 4'));
    await tester.pumpAndSettle();
    await shot(tester, '15_saved');
    await tester.tap(find.byTooltip('Remove from saved').first);
    await tester.pumpAndSettle();
    expect(app.state.isSaved('PSA-23-1'), isFalse);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(app.state.isSaved('PSA-23-1'), isTrue);
    // The message goes away by itself.
    await tester.tap(find.byTooltip('Remove from saved').first);
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOne);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsNothing);
    // Genesis 1:1 has no page of its own, so it opens in its chapter.
    await tester.tap(find.text('Genesis 1:1'));
    await tester.pumpAndSettle();
    expect(find.byType(BibleScreen), findsOne);
  });

  phoneTest('a verse is saved from its chapter', (tester) async {
    final app = await open(tester, saved: {...bought, 'reading': 'JHN-3'});
    await openFromMenu(tester, 'Bible');
    await tester.ensureVisible(find.textContaining('only born Son').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('so loved the world'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save verse').hitTestable());
    await tester.pumpAndSettle();
    expect(app.state.isSaved('JHN-3-16'), isTrue);
  });

  phoneTest('colors are free to choose', (tester) async {
    final app = await open(tester);
    await openFromMenu(tester, 'Colors');
    await tester.tap(find.text('Stained glass'));
    await tester.pumpAndSettle();
    expect(app.state.color, 'glass');
    expect(app.widgets.published.last.theme, 'glass');
    await shot(tester, '09_colors');
    await tester.ensureVisible(find.bySemanticsLabel('Rose'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Rose'));
    await tester.pumpAndSettle();
    expect(app.state.lookOf(app.state.dailyVerse).theme.id, 'rose');
    expect(find.textContaining('Rose, for'), findsOne);
  });

  phoneTest('all ten colors', (tester) async {
    final app = await open(tester, saved: bought, size: const Size(2040, 1500));
    final feed = app.state.verses;
    Widget page(int i) => SizedBox(
      width: 390,
      height: 730,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: VersePage(verse: feed[i]),
      ),
    );
    openScreen(
      tester.element(find.byType(VersePage).first),
      Material(
        color: Colors.grey,
        child: Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (var i = 0; i < 10; i++) page(i)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await shot(tester, '16_all_colors');
  });

  phoneTest('dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(
      tester,
      saved: {
        'saved': ['PSA-23-1'],
      },
    );
    await shot(tester, '17_dark_verse');
    await goToTab(tester, 'Menu');
    await shot(tester, '18_dark_menu');
  });

  for (final (width, height) in [(375.0, 667.0), (430.0, 932.0)]) {
    for (final scale in [1.0, 1.35, 2.0, 3.1]) {
      final name = '${width.toInt()}_text_$scale';
      phoneTest('everything fits $name', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final app = await open(tester, size: Size(width, height));
        await shot(tester, '20_verse_$name');
        // The arrow covers nothing, and nothing covers it.
        final sign = tester.getRect(arrow);
        final bar = find.text('Tap to read more').hitTestable();
        expect(sign.bottom, lessThan(tester.getRect(bar).top));
        expect(onUp, findsOne);
        final said = tester.getRect(onUp);
        expect(said.left, greaterThan(20));
        expect(sign.top, lessThanOrEqualTo(said.top));
        await goToTab(tester, 'Menu');
        await shot(tester, '21_menu_$name');
        await tester.drag(find.byType(MenuPage), const Offset(0, -2500));
        await tester.pumpAndSettle();
        await goToTab(tester, 'Comfort');
        // Every verse, as it stands on a page of its own.
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        for (final verse in app.state.verses.where(
          (v) => v.freeRank % 12 == 0,
        )) {
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => VerseScreen(verse: verse)),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: verse.id);
          navigator.pop();
          await tester.pumpAndSettle();
        }
      });
    }
  }

  phoneTest('long text scrolls, then the swipe turns the page', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final app = await open(tester, size: const Size(375, 667));
    final feed = app.state.feed(allTopics);
    var swipes = 0;
    while (onScreen(tester) == feed[0]) {
      await swipe(tester, up);
      expect(++swipes, lessThan(30));
    }
    expect(swipes, greaterThan(2));
    expect(onScreen(tester), feed[1]);
    // The new page starts at its top, so one swipe goes back.
    await swipe(tester, down);
    expect(onScreen(tester), feed[0]);

    // Turning back halfway leaves the page where it was.
    final finger = await tester.startGesture(const Offset(180, 400));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 60));
    await finger.moveBy(const Offset(0, -80));
    await finger.moveBy(const Offset(0, -80));
    await finger.up();
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[0]);
    expect(tester.getTopLeft(find.byType(VersePage).first).dx, 0);
  });

  phoneTest('the offer never traps anyone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, size: const Size(375, 667));
    await goToTab(tester, 'Hope');
    final offer = find.byType(OfferPage).hitTestable();
    for (var i = 0; offer.evaluate().isEmpty; i++) {
      await swipe(tester, up);
      expect(i, lessThan(30));
    }
    for (var i = 0; i < 12; i++) {
      await swipe(tester, up);
    }
    expect(offer, findsOne);
    for (var i = 0; offer.evaluate().isNotEmpty; i++) {
      await swipe(tester, down);
      expect(i, lessThan(30));
    }
    expect(onScreen(tester).topic, 'hope');
    expect(tester.takeException(), isNull);
  });

  phoneTest('VoiceOver can read and turn the pages', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await open(tester);
    final feed = app.state.feed(allTopics);
    expect(
      tester.getSemantics(find.widgetWithText(Tab, 'For you')),
      isSemantics(isSelected: true, label: 'For you\nTab 2 of 12'),
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    tester.semantics.customAction(
      find.semantics.byLabel(app.state.textOf(feed[0]).text),
      const CustomSemanticsAction(label: 'Next verse'),
    );
    await tester.pumpAndSettle();
    expect(onScreen(tester), feed[1]);
    await goToTab(tester, 'Menu');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  phoneTest('with reduced motion the tabs change at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    await tester.tap(find.widgetWithText(Tab, 'Hope'));
    await tester.pump();
    await tester.pump();
    expect(onScreen(tester).topic, 'hope');
    await tester.pumpAndSettle();
  });

  phoneTest('a whole Bible can be read, chapter by chapter', (tester) async {
    final app = await open(tester, saved: trial);
    await openFromMenu(tester, 'Bible');
    expect(find.text('John 1'), findsOne);
    await shot(tester, '10_bible');
    await tester.tap(find.text('Luke 24'));
    await tester.pumpAndSettle();
    expect(find.text('Luke 24'), findsOne);

    await tester.tap(find.text('Luke 24'));
    await tester.pumpAndSettle();
    await shot(tester, '11_books');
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

  phoneTest('poetry is set in lines', (tester) async {
    final app = await open(tester, saved: {...trial, 'reading': 'PSA-24'});
    await tester.runAsync(() => app.state.setBible(bibleInfo('bsb')));
    await openFromMenu(tester, 'Bible');
    await shot(tester, '12_poetry');
    final selah = find.text('Selah').first;
    await tester.ensureVisible(selah);
    await tester.pumpAndSettle();
    expect(tester.getTopRight(selah).dx, greaterThan(340));
    await tester.runAsync(() => app.state.setBible(bibleInfo('web')));
    await tester.pumpAndSettle();
    await shot(tester, '13_poetry_web');
    // The largest text size must still fit.
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await shot(tester, '14_poetry_largest_text');
    expect(tester.takeException(), isNull);
  });

  phoneTest('the wallpaper steps fit the largest text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, saved: trial, size: const Size(375, 667));
    await goToTab(tester, 'Menu');
    await tester.ensureVisible(find.text('Wallpapers'));
    await tester.pumpAndSettle();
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

  phoneTest('help shows the address and both pages', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HelpScreen(email: 'help@app.test', website: 'https://app.test/'),
      ),
    );
    expect(find.text('help@app.test'), findsOne);
    expect(find.text('Common questions'), findsOne);
    expect(find.text('Privacy policy'), findsOne);
  });

  phoneTest('a wallpaper is drawn at full phone resolution', (tester) async {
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
