import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/services/access.dart';
import 'package:verse_app/src/services/shop.dart';
import 'package:verse_app/src/ui/bible_screen.dart';
import 'package:verse_app/src/ui/modules.dart';
import 'package:verse_app/src/ui/settings_screen.dart';
import 'package:verse_app/src/ui/unlock_screen.dart';
import 'package:verse_app/src/ui/wallpaper_screen.dart';
import 'package:verse_app/src/ui/widget_guide_screen.dart';

import 'support.dart';

/// A shop that gives the prepared answers in turn, and then the last one.
class PreparedShop extends SimulatedShop {
  PreparedShop(this.answers) : super(clock: () => now);
  final List<Offer> answers;
  int asked = 0;

  @override
  bool get isSimulated => false;

  @override
  Future<Offer> offer() async =>
      answers[asked < answers.length ? asked++ : answers.length - 1];
}

class SlowShop extends SimulatedShop {
  final answer = Completer<void>();

  @override
  Future<void> check() async {}

  @override
  Future<void> restore() => answer.future;
}

const ready = Offer(price: r'$9.99', hasTrial: true);
const silent = Offer(
  problem: OfferProblem.noAnswer,
  detail: 'storekit2_products_error: The Internet connection appears offline.',
);
const notYet = Offer(
  problem: OfferProblem.notOffered,
  detail: 'Not offered yet: trial_7day, full_unlock',
);

/// Stands in for the in_app_purchase plugin.
class FakeStore implements InAppPurchase {
  FakeStore({this.found = const {}, this.error, this.isAllowed = true});
  Set<String> found;
  IAPError? error;
  bool isAllowed;

  @override
  Future<bool> isAvailable() async => isAllowed;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids.intersection(found))
            ProductDetails(
              id: id,
              title: id,
              description: '',
              price: id == 'full_unlock' ? '9,99 €' : '0,00 €',
              rawPrice: 9.99,
              currencyCode: 'EUR',
            ),
        ],
        notFoundIDs: ids.difference(found).toList(),
        error: error,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Shows one screen as the app would. [screen] is opened from an empty page, so
/// that it has a way back.
Future<TestApp> show(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object> saved = const {},
  SimulatedShop? store,
  Size size = const Size(393, 852),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  Future<void> Function(TestApp app)? before,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 118, bottom: 68);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final app = (await tester.runAsync(() async {
    final app = await makeApp(
      saved: saved,
      store: store ?? PreparedShop([ready]),
    );
    await before?.call(app);
    return app;
  }))!;
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    AppScope(
      notifier: app.state,
      child: MaterialApp(
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        theme: appTheme(brightness),
        home: const Scaffold(body: Text('Home')),
      ),
    ),
  );
  navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
  return app;
}

/// The offer as the feed holds it: below a tab bar, in a page view.
Widget feedWith(Widget offer) => Scaffold(
  body: Column(
    children: [
      Container(height: 105, color: const Color(0xFF141416)),
      Expanded(
        child: PageView(
          scrollDirection: Axis.vertical,
          controller: PageController(initialPage: 1),
          children: [
            const Center(child: Text('Last free verse')),
            offer,
          ],
        ),
      ),
    ],
  ),
);

/// Run with `--update-goldens` to refresh the pictures in test/shots_access.
Future<void> shot(WidgetTester tester, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('shots_access/$name.png'),
);

VoidCallback? press(WidgetTester tester, String label) => tester
    .widget<FilledButton>(
      find.ancestor(of: find.text(label), matching: find.byType(FilledButton)),
    )
    .onPressed;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  void later(int days) => now = DateTime(2026, 12, 25 + days, 9);

  group('free verses', () {
    List<int> ranks(TestApp app, [String topic = allTopics]) => [
      for (final v in app.state.feed(topic)) v.freeRank,
    ];

    test('ten on the first day, then one more every day', () async {
      final app = await makeApp();
      expect(app.state.freeCount, 10);
      expect(ranks(app), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
      expect(app.state.dailyVerse.id, 'JHN-14-27');

      now = DateTime(2026, 12, 25, 23, 59);
      expect(app.state.freeCount, 10);
      now = DateTime(2026, 12, 26);
      expect(app.state.freeCount, 11);
      expect(app.state.dailyVerse.freeRank, 10);
      expect(ranks(app), [10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]);

      later(289);
      expect(app.state.freeCount, 299);
      later(290); // Day 291.
      expect(app.state.freeCount, 300);
      expect(app.state.verses.every(app.state.canOpen), isTrue);
      expect(app.state.dailyVerse.freeRank, 299);
      // With nothing left to add, today's verse still changes every day.
      final seen = <String>{};
      for (var day = 291; day < 321; day++) {
        later(day);
        seen.add(app.state.dailyVerse.id);
        expect(app.state.feed(allTopics), hasLength(300));
        expect(app.state.feed(allTopics).first, app.state.dailyVerse);
      }
      expect(seen, hasLength(30));
    });

    test('each topic starts with one', () async {
      final app = await makeApp();
      for (final topic in topics.keys) {
        final feed = app.state.feed(topic);
        expect(feed, hasLength(1), reason: topic);
        expect(feed.single.topic, topic);
      }
      later(10);
      for (final topic in topics.keys) {
        expect(app.state.feed(topic), hasLength(2), reason: topic);
      }
      final newest = app.state.dailyVerse;
      expect(app.state.feed(newest.topic).first, newest);
    });

    test('a clock that is set back takes nothing away', () async {
      final app = await makeApp();
      later(5);
      app.state.access.refresh();
      expect(app.state.freeCount, 15);
      final newest = app.state.dailyVerse;

      later(4);
      app.state.access.refresh();
      expect(app.state.freeCount, 15);
      expect(app.state.dailyVerse, newest);
      later(5);
      expect(app.state.freeCount, 15);
      later(6);
      app.state.access.refresh();
      expect(app.state.freeCount, 16);

      later(-40);
      app.state.access.refresh();
      expect(app.state.freeCount, 16);
      expect(app.state.feed(allTopics), hasLength(16));
    });

    test('a first day in the far future does not stop the count', () async {
      final app = await makeApp(saved: {'first_day': dayNumber(now) + 900});
      expect(app.state.freeCount, 10);
      later(1);
      expect(app.state.freeCount, 11);
    });

    test('count the same in the widget after flying west', () async {
      // Opened first on December 26 in Tokyo, then on the 25th in New York.
      final app = await makeApp(saved: {'first_day': dayNumber(now) + 1});
      final sent = app.widgets.published.last;
      later(1);
      expect(app.state.freeCount, 10);
      expect(freeAtStart + dayNumber(now) - sent.firstDay, 10);
    });

    test('stay free during and after the trial, and after a refund', () async {
      final app = await makeApp();
      later(3);
      await app.shop.buy(ShopProduct.trial);
      expect(app.state.feed(allTopics), hasLength(300));
      later(10);
      expect(app.state.access.level, AccessLevel.ended);
      expect(app.state.freeCount, 20);
      expect(app.state.feed(allTopics), hasLength(20));
      expect(app.state.canReadChapter('JHN', 14), isTrue);

      await app.shop.buy(ShopProduct.unlock);
      expect(app.state.feed(allTopics), hasLength(300));
      later(11);
      await app.shop.refund(ShopProduct.unlock);
      expect(app.state.feed(allTopics), hasLength(21));
    });

    test('count from the trial after a new installation', () async {
      final keychain = FakeTrialMemory();
      final first = await makeApp(memory: keychain);
      later(2);
      await first.shop.buy(ShopProduct.trial);
      later(30);
      final second = await makeApp(memory: keychain);
      expect(second.state.access.level, AccessLevel.ended);
      expect(second.state.freeCount, 10 + 28);
    });

    test('open their chapters, and the Bible starts at one of them', () async {
      final app = await makeApp(saved: {'reading': 'GEN-1'});
      expect(app.state.canReadChapter('JHN', 14), isTrue);
      expect(app.state.canReadChapter('JHN', 15), isFalse);
      expect(app.state.readingPlace, (book: 'JHN', chapter: 14));
      await app.shop.buy(ShopProduct.trial);
      expect(app.state.canReadChapter('JHN', 15), isTrue);
      expect(app.state.readingPlace, (book: 'GEN', chapter: 1));
    });
  });

  group("Apple's answer", () {
    const both = {'trial_7day', 'full_unlock'};

    test('with both purchases', () async {
      final offer = await AppStoreShop(FakeStore(found: both)).offer();
      expect(offer.price, '9,99 €');
      expect(offer.isComplete, isTrue);
      expect(offer.detail, isNull);
    });

    test('without any means that they are not offered yet', () async {
      // The plugin reports an empty answer as an error of its own.
      final offer = await AppStoreShop(
        FakeStore(
          error: IAPError(
            source: 'app_store',
            code: 'storekit_no_response',
            message: 'StoreKit: Failed to get response from platform.',
          ),
        ),
      ).offer();
      expect(offer.problem, OfferProblem.notOffered);
      expect(offer.detail, 'Not offered yet: trial_7day, full_unlock');
    });

    test('that never came is told apart', () async {
      final offer = await AppStoreShop(
        FakeStore(
          error: IAPError(
            source: 'app_store',
            code: 'storekit2_products_error',
            message: 'offline',
          ),
        ),
      ).offer();
      expect(offer.problem, OfferProblem.noAnswer);
      expect(offer.detail, 'storekit2_products_error: offline');
    });

    test('with only one of them keeps what is there', () async {
      final store = FakeStore(found: {'full_unlock'});
      final shop = AppStoreShop(store);
      final first = await shop.offer();
      expect(first.price, '9,99 €');
      expect((first.hasTrial, first.isComplete), (false, false));
      expect(first.problem, isNull);
      store.found = both;
      expect((await shop.offer()).isComplete, isTrue);
    });

    test('is not used while purchases are turned off', () async {
      final offer = await AppStoreShop(FakeStore(found: both, isAllowed: false))
          .offer();
      expect(offer.problem, OfferProblem.notAllowed);
    });
  });

  group('the offer', () {
    testWidgets('says what the trial is before it can start', (tester) async {
      final app = await show(tester, feedWith(const OfferPage()));
      expect(find.text('You’ve read your 10 free verses'), findsOne);
      expect(
        find.text(
          'A new free verse opens tomorrow, and another every day after that.',
        ),
        findsOne,
      );
      expect(find.textContaining('all 300 verses'), findsOne);
      // App Store rule 3.1.1.
      expect(
        find.text(
          'The trial is free for 7 days. Then everything beyond your free '
          r'verses closes, unless you pay $9.99 once. It is not a '
          'subscription, and nothing is charged automatically.',
        ),
        findsOne,
      );
      expect(find.text(r'Buy once for $9.99'), findsOne);
      expect(find.textContaining('—'), findsNothing);
      await shot(tester, '01_offer');

      await tester.tap(find.text('Start the 7-day Trial'));
      await tester.pumpAndSettle();
      expect(app.state.access.level, AccessLevel.trial);
      expect(find.text('7 free days left'), findsOne);
      expect(find.text('Start the 7-day Trial'), findsNothing);
    });

    testWidgets('for a topic, and on a later day', (tester) async {
      final app = await show(
        tester,
        feedWith(const OfferPage(topic: 'peace')),
        brightness: Brightness.dark,
      );
      expect(find.text('More on peace is in the full app'), findsOne);
      await shot(tester, '02_offer_topic_dark');
      later(4);
      app.state.access.refresh();
      await tester.pumpWidget(
        AppScope(
          notifier: app.state,
          child: const MaterialApp(home: Scaffold(body: OfferPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You’ve read your 14 free verses'), findsOne);
    });

    testWidgets('promises no new verse once all are open', (tester) async {
      await show(
        tester,
        feedWith(const OfferPage()),
        saved: {'first_day': dayNumber(now) - 400},
      );
      expect(find.text('You’ve read all 300 verses'), findsOne);
      expect(find.textContaining('tomorrow'), findsNothing);
    });

    testWidgets('buys the full app', (tester) async {
      final app = await show(tester, const UnlockScreen());
      await tester.tap(find.text(r'Buy once for $9.99'));
      await tester.pumpAndSettle();
      expect(app.state.access.level, AccessLevel.unlocked);
      expect(find.text('Everything is open'), findsOne);
      await shot(tester, '06_unlocked');
    });

    testWidgets('has a page of its own with a way back', (tester) async {
      await show(tester, const UnlockScreen());
      expect(find.text('Open the full app'), findsOne);
      expect(find.text('Privacy'), findsOne);
      expect(find.text('Help and contact'), findsOne);
      await shot(tester, '03_unlock');
      await tester.tap(find.text('Restore purchase'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No purchase of the full app'), findsOne);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOne);
    });

    testWidgets('while the trial runs, and once it is over', (tester) async {
      final app = await show(
        tester,
        const UnlockScreen(),
        before: (app) => app.shop.buy(ShopProduct.trial),
      );
      expect(find.text('7 free days left'), findsOne);
      expect(find.text(r'Buy once for $9.99'), findsOne);
      await shot(tester, '04_trial_running');
      later(7);
      app.state.access.timeIsUp();
      await tester.pumpAndSettle();
      expect(find.text('Your 7 free days are over'), findsOne);
      expect(find.text('Start the 7-day Trial'), findsNothing);
      expect(find.text(r'Buy once for $9.99'), findsOne);
      await shot(tester, '05_trial_over');
    });
  });

  testWidgets('a restore that ends after its page has gone is quiet', (
    tester,
  ) async {
    final store = SlowShop();
    await show(tester, const UnlockScreen(), store: store);
    await tester.tap(find.text('Restore purchase'));
    // The whole app begins again as soon as everything opens.
    await tester.pumpWidget(const SizedBox());
    store.answer.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('a missing price', () {
    testWidgets('keeps the trial off until it arrives', (tester) async {
      final store = PreparedShop([silent, silent, ready]);
      final app = await show(tester, feedWith(const OfferPage()), store: store);
      expect(find.text('The App Store did not answer'), findsOne);
      expect(find.textContaining('Your free verses stay open'), findsOne);
      expect(find.text('Start the 7-day Trial'), findsNothing);
      expect(app.state.feed(allTopics), hasLength(10));
      await shot(tester, '07_no_answer');

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(store.asked, 2);
      expect(find.text('Try again'), findsOne);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsNothing);
      expect(press(tester, 'Start the 7-day Trial'), isNotNull);
      expect(find.text(r'Buy once for $9.99'), findsOne);
    });

    testWidgets('is asked for again by hand and on return', (tester) async {
      final store = PreparedShop([
        for (var i = 0; i < 6; i++) notYet,
        silent,
        ready,
      ]);
      final app = await show(tester, const UnlockScreen(), store: store);
      expect(find.text('The full app is not on sale yet'), findsOne);
      expect(find.text('Not offered yet: trial_7day, full_unlock'), findsOne);
      await shot(tester, '08_not_offered');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 45));
      expect(store.asked, 5);
      await tester.pump(const Duration(minutes: 5));
      expect(store.asked, 5);

      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(store.asked, 6);
      app.state.access.refresh();
      await tester.pumpAndSettle();
      expect(find.text('The App Store did not answer'), findsOne);
      app.state.access.refresh();
      await tester.pumpAndSettle();
      expect(find.text(r'Buy once for $9.99'), findsOne);
    });

    testWidgets('shows both ways, switched off, while loading', (tester) async {
      final app = await show(tester, const SizedBox());
      app.state.access.prices.offer = null;
      // Drawn before the first answer can arrive.
      await tester.pumpWidget(
        AppScope(
          notifier: app.state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appTheme(Brightness.light),
            home: feedWith(const OfferPage()),
          ),
        ),
      );
      expect(press(tester, 'Start the 7-day Trial'), isNull);
      expect(press(tester, 'Buy once'), isNull);
      expect(find.text('Getting the price…'), findsOne);
      await shot(tester, '09_loading');
      await tester.pumpAndSettle();
      expect(press(tester, 'Start the 7-day Trial'), isNotNull);
    });

    testWidgets('of the trial alone still sells the app', (tester) async {
      await show(
        tester,
        const UnlockScreen(),
        store: PreparedShop([const Offer(price: r'$9.99'), ready]),
      );
      expect(find.text('Start the 7-day Trial'), findsNothing);
      expect(press(tester, r'Buy once for $9.99'), isNotNull);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(press(tester, 'Start the 7-day Trial'), isNotNull);
    });
  });

  group('the Bible', () {
    testWidgets('stays at a free chapter and offers the rest', (tester) async {
      final app = await show(
        tester,
        const BibleScreen(book: 'JHN', chapter: 14),
      );
      expect(find.text('John 14'), findsOne);
      await shot(tester, '10_bible_free');
      await tester.tap(find.text('John 15'));
      await tester.pumpAndSettle();
      expect(find.text('John 15 is in the full app'), findsOne);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('John 14'), findsOne);
      expect(app.state.readingPlace, (book: 'JHN', chapter: 14));

      // Saving inside a free chapter is free.
      final verse = find.textContaining('Peace I leave with you');
      await tester.ensureVisible(verse);
      await tester.pumpAndSettle();
      await tester.tap(verse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save verse'));
      await tester.pumpAndSettle();
      expect(app.state.isSaved('JHN-14-27'), isTrue);
    });

    testWidgets('marks the free chapters in the chooser', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, const BibleScreen(book: 'JHN', chapter: 14));
      await tester.tap(find.text('John 14'));
      await tester.pumpAndSettle();
      expect(find.text('2 free chapters'), findsOne); // John 3 and 14.
      expect(find.bySemanticsLabel('John 14, free'), findsOne);
      await tester.ensureVisible(find.bySemanticsLabel('John 14, free'));
      await tester.pumpAndSettle();
      await shot(tester, '11_chooser');
      await tester.ensureVisible(find.bySemanticsLabel('John 4'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('John 4'));
      await tester.pumpAndSettle();
      expect(find.text('John 4 is in the full app'), findsOne);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('John 3, free'));
      await tester.pumpAndSettle();
      expect(find.text('John 3'), findsOne);
      semantics.dispose();
    });

    testWidgets('shows the offer in place of a closed chapter', (tester) async {
      final app = await show(
        tester,
        const BibleScreen(book: 'GEN', chapter: 1, verse: 1),
      );
      expect(find.text('Genesis 1 is in the full app'), findsOne);
      expect(find.textContaining('In the beginning'), findsNothing);
      expect(app.state.readingPlace, (book: 'JHN', chapter: 14));
      await tester.tap(find.text('Start the 7-day Trial'));
      await tester.pumpAndSettle();
      expect(find.textContaining('In the beginning'), findsOne);
    });
  });

  testWidgets('wallpapers can be tried, and saved with the full app', (
    tester,
  ) async {
    await show(tester, const WallpaperScreen());
    await tester.tap(find.text('Halo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to Photos'));
    await tester.pumpAndSettle();
    expect(find.text('Saving wallpapers is in the full app'), findsOne);
  });

  testWidgets('settings let everyone choose the Bible', (tester) async {
    final app = await show(tester, const SettingsScreen());
    expect(find.text('Card colors'), findsNothing);
    await shot(tester, '12_settings');
    await tester.runAsync(() async {
      await tester.tap(find.text('Berean Standard Bible'));
      while (app.state.bible.id != 'bsb') {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('The full app'));
    await tester.pumpAndSettle();
    expect(find.byType(UnlockScreen), findsOne);
  });

  group('the largest text on the smallest phone', () {
    const small = Size(375, 667);
    final screens = <String, Widget>{
      'offer': feedWith(const OfferPage(topic: 'forgiveness')),
      'unlock': const UnlockScreen(),
      'bible': const BibleScreen(book: 'PSA', chapter: 23),
      'chooser': const BookPicker(current: 'PSA'),
      'wallpapers': const WallpaperScreen(),
      'settings': const SettingsScreen(),
      'guide': const WidgetGuideScreen(),
      'privacy': const PrivacyScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('fits: $name', (tester) async {
        await show(tester, screen, size: small, textScale: 3.1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('fits: a missing price', (tester) async {
      await show(
        tester,
        const UnlockScreen(),
        size: small,
        textScale: 3.1,
        store: PreparedShop([notYet, ready]),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a swipe at the edge leaves the offer', (tester) async {
      await show(
        tester,
        feedWith(const OfferPage()),
        size: small,
        textScale: 3.1,
      );
      await shot(tester, '13_offer_largest_text');
      final page = find.byType(OfferPage);
      // Reads on first.
      await tester.drag(page, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Last free verse').hitTestable(), findsNothing);
      await tester.drag(page, const Offset(0, 250));
      await tester.pumpAndSettle();
      expect(find.text('Last free verse').hitTestable(), findsNothing);
      await tester.drag(page, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.text('Last free verse').hitTestable(), findsOne);
    });

    testWidgets('a quick flick at the edge leaves it too', (tester) async {
      await show(
        tester,
        feedWith(const OfferPage()),
        size: small,
        textScale: 3.1,
      );
      await tester.fling(find.byType(OfferPage), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Last free verse').hitTestable(), findsOne);
    });
  });

  testWidgets('an offer that fits leaves the swipe to the feed', (
    tester,
  ) async {
    await show(tester, feedWith(const OfferPage()));
    await tester.fling(find.byType(OfferPage), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Last free verse').hitTestable(), findsOne);
  });

  testWidgets('the offer fits a small phone', (tester) async {
    await show(tester, feedWith(const OfferPage()), size: const Size(375, 667));
    expect(tester.takeException(), isNull);
    await shot(tester, '14_offer_small_phone');
  });
}
