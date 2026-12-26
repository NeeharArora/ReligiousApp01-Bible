import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:verse_app/src/ui/widget_interval_screen.dart';

import 'support.dart';

/// A shop that gives the prepared answers in turn, and then the last one.
class PreparedShop extends TestShop {
  PreparedShop(this.answers);
  final List<Offer> answers;
  int asked = 0;

  @override
  bool get isSimulated => false;

  @override
  Future<Offer> offer() async =>
      answers[asked < answers.length ? asked++ : answers.length - 1];
}

class SlowShop extends TestShop {
  final answer = Completer<bool>();

  @override
  Future<bool> sync() => answer.future;
}

const ready = Offer(price: r'$9.99', trial: Period(1, 'week'));

/// For someone who has already had the free days.
const noTrial = Offer(price: r'$9.99');
const silent = Offer(
  problem: OfferProblem.noAnswer,
  detail: 'no_answer: The Internet connection appears offline.',
);
const notYet = Offer(
  problem: OfferProblem.notOffered,
  detail: 'Not offered yet: premium_monthly',
);
const subscribe = r'Subscribe for $9.99 a month';

/// Shows one screen as the app would. [screen] is opened from an empty page, so
/// that it has a way back.
Future<TestApp> show(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object> saved = const {},
  TestShop? store,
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

/// An iPhone on which Apple's own sheet can't be shown.
class _NoSheet extends TestShop {
  @override
  Future<void> manage() async => throw const ShopException('no window');
}

/// Collects the addresses that the app opens in the browser.
List<String> watchAddresses() {
  final opened = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    opened.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return opened;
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

    test('stay free during and after Premium, and after a refund', () async {
      final app = await makeApp();
      later(3);
      await app.access.buy();
      await app.access.manage();
      expect(app.state.feed(allTopics), hasLength(300));
      later(10);
      expect(app.access.hasEnded, isTrue);
      expect(app.state.freeCount, 20);
      expect(app.state.feed(allTopics), hasLength(20));
      expect(app.state.canReadChapter('JHN', 14), isTrue);

      await app.access.buy();
      expect(app.state.feed(allTopics), hasLength(300));
      later(11);
      await app.shop.refund();
      expect(app.state.feed(allTopics), hasLength(21));
    });

    test('open their chapters, and the Bible starts at one of them', () async {
      final app = await makeApp(saved: {'reading': 'GEN-1'});
      expect(app.state.canReadChapter('JHN', 14), isTrue);
      expect(app.state.canReadChapter('JHN', 15), isFalse);
      expect(app.state.readingPlace, (book: 'JHN', chapter: 14));
      await app.access.buy();
      expect(app.state.canReadChapter('JHN', 15), isTrue);
      expect(app.state.readingPlace, (book: 'GEN', chapter: 1));
    });
  });

  group("Apple's answer", () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <String>[];
    late AppStoreShop shop;

    /// Stands in for `SubscriptionStore` in AppDelegate.swift.
    void answer(Object? Function(String method) reply) {
      asked.clear();
      shop = AppStoreShop();
      messenger.setMockMethodCallHandler(AppStoreShop.channel, (call) async {
        expect(call.arguments, anyOf('premium_monthly', isNull));
        asked.add(call.method);
        return reply(call.method);
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(AppStoreShop.channel, null),
      );
    }

    int at(int days) =>
        DateTime.now().add(Duration(days: days)).millisecondsSinceEpoch;

    test('with a price and free days', () async {
      answer(
        (_) => {
          'canPay': true,
          'price': '9,99 €',
          'unit': 'month',
          'count': 1,
          'trialUnit': 'week',
          'trialCount': 1,
        },
      );
      final offer = await shop.offer();
      expect((offer.price, offer.isComplete), ('9,99 €', true));
      expect(offer.period.perPeriod, 'a month');
      expect(offer.period.often, 'every month');
      expect(offer.trial!.length, '7 days');
      expect(offer.detail, isNull);
    });

    test('without free days for someone who has had them', () async {
      answer(
        (_) => {'canPay': true, 'price': '9,99 €', 'unit': 'month', 'count': 1},
      );
      expect((await shop.offer()).trial, isNull);
    });

    test('tells apart why there is no price', () async {
      answer((_) => {'canPay': true});
      var offer = await shop.offer();
      expect(offer.problem, OfferProblem.notOffered);
      expect(offer.detail, 'Not offered yet: premium_monthly');

      answer((_) => throw PlatformException(code: 'no_answer', message: 'off'));
      offer = await shop.offer();
      expect(offer.problem, OfferProblem.noAnswer);
      expect(offer.detail, 'no_answer: off');

      answer((_) => {'canPay': false, 'price': r'$9.99'});
      expect((await shop.offer()).problem, OfferProblem.notAllowed);
    });

    test('about a running subscription', () async {
      final ends = at(20);
      answer(
        (_) => {
          'ends': ends,
          'since': at(-40),
          'isTrial': false,
          'isRevoked': false,
          'isActive': true,
          'willRenew': false,
          'needsPayment': false,
          'signed': at(0),
        },
      );
      final found = (await shop.subscription())!;
      expect(found.endsAt.millisecondsSinceEpoch, ends);
      expect(
        (found.willRenew, found.isTrial, found.isOver),
        (false, false, false),
      );
      expect(found.since, isNotNull);
    });

    test('is final only when Apple gave it after the end', () async {
      Map<String, Object> expired(int signed) => {
        'ends': at(-1),
        'isActive': false,
        'willRenew': true,
        'signed': at(signed),
      };
      // An old copy, read without internet.
      answer((_) => expired(-9));
      expect((await shop.subscription())!.isOver, isFalse);
      answer((_) => expired(0));
      expect((await shop.subscription())!.isOver, isTrue);
      answer((_) => {'ends': at(9), 'isRevoked': true});
      expect((await shop.subscription())!.isOver, isTrue);
    });

    test('is missing without a subscription or an answer', () async {
      answer((_) => null);
      expect(await shop.subscription(), isNull);
      answer((_) => throw PlatformException(code: 'failed'));
      expect(await shop.subscription(), isNull);
    });

    test('to a purchase', () async {
      answer((_) => {'ends': at(7), 'isTrial': true, 'isRevoked': false});
      final bought = await shop.buy();
      expect(bought.outcome, BuyOutcome.bought);
      expect(bought.subscription!.isTrial, isTrue);
      expect(bought.subscription!.willRenew, isTrue);
      answer((_) => {'outcome': 'pending'});
      expect((await shop.buy()).outcome, BuyOutcome.pending);
      answer((_) => {'outcome': 'cancelled'});
      expect((await shop.buy()).outcome, BuyOutcome.cancelled);
      answer((_) => throw PlatformException(code: 'cancelled'));
      expect((await shop.buy()).outcome, BuyOutcome.cancelled);
      answer((_) => throw PlatformException(code: 'not_allowed'));
      await expectLater(
        shop.buy(),
        throwsA(
          isA<ShopException>().having(
            (e) => e.message,
            'message',
            contains('Screen Time'),
          ),
        ),
      );
    });

    test('to restoring and managing', () async {
      answer((_) => null);
      expect(await shop.sync(), isTrue);
      await shop.manage();
      expect(asked, ['sync', 'manage']);
      answer((_) => throw PlatformException(code: 'cancelled'));
      expect(await shop.sync(), isFalse);
      answer((_) => throw PlatformException(code: 'failed'));
      await expectLater(shop.manage(), throwsA(isA<ShopException>()));
    });

    test('arrives by itself when something changes', () async {
      answer((_) => null);
      var changes = 0;
      shop.onChange = () => changes++;
      shop.start();
      await messenger.handlePlatformMessage(
        AppStoreShop.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('changed'),
        ),
        (_) {},
      );
      expect(changes, 1);
    });

    test('is asked for under the same names in Swift', () {
      final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      for (final name in [
        'verse_app/subscription', 'changed', //
        'offer', 'status', 'buy', 'sync', 'manage',
        'cancelled', 'no_answer', 'not_allowed', 'pending',
        'canPay', 'price', 'unit', 'count', 'trialUnit', 'trialCount',
        'ends', 'since', 'isTrial', 'isRevoked', 'isActive', 'willRenew',
        'needsPayment', 'signed', 'graceEnds',
      ]) {
        expect(swift, contains('"$name"'));
      }
    });
  });

  test('half an answer from Apple does not wipe out a whole one', () async {
    final app = await makeApp();
    final ends = now.add(const Duration(days: 10));
    await app.shop.change(Subscription(endsAt: ends, willRenew: false));
    await app.shop.change(Subscription(endsAt: ends, isPartial: true));
    expect(app.access.willRenew, isFalse);

    // The next period does count, even if that is all Apple said.
    final later = ends.add(const Duration(days: 30));
    await app.shop.change(Subscription(endsAt: later, isPartial: true));
    expect(app.access.endsAt, later);
  });

  test('a running subscription replaces a refunded one', () async {
    final app = await makeApp();
    await app.shop.change(
      Subscription(endsAt: now.add(const Duration(days: 20)), isOver: true),
    );
    expect(app.access.isOpen, isFalse);
    await app.shop.change(
      Subscription(endsAt: now.add(const Duration(days: 10))),
    );
    expect(app.access.isOpen, isTrue);
  });

  test('periods read as people say them', () {
    expect(const Period(1, 'day').length, '1 day');
    expect(const Period(2, 'week').length, '14 days');
    expect(const Period(1, 'month').length, '1 month');
    expect(const Period(1, 'year').perPeriod, 'a year');
    expect(const Period(3, 'month').perPeriod, 'every 3 months');
  });

  group('the offer', () {
    double sizeOf(WidgetTester tester, String text) => tester
        .widget<RichText>(
          find.descendant(
            of: find.text(text).first,
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!
        .fontSize!;

    testWidgets('says everything before anyone pays', (tester) async {
      final app = await show(tester, feedWith(const OfferPage()));
      expect(find.text('You’ve read your 10 free verses'), findsOne);
      expect(find.text('Premium Monthly'), findsOne);
      expect(find.textContaining('All 300 verses'), findsOne);
      // App Store rule 3.1.2.
      const terms =
          r'7 days free, then $9.99 a month. Renews every month until you '
          'cancel.';
      expect(find.text(terms), findsOne);
      expect(find.textContaining('at least 24 hours before'), findsOne);
      expect(sizeOf(tester, r'$9.99 a month'), greaterThan(30));
      expect(sizeOf(tester, terms), lessThan(16));
      expect(find.textContaining('free'), findsNWidgets(3));
      for (final link in ['Restore purchases', 'Terms of Use', 'Privacy']) {
        expect(find.text(link), findsOne);
      }
      expect(find.textContaining('—'), findsNothing);
      await shot(tester, '01_offer');

      await tester.tap(find.text(subscribe));
      await tester.pumpAndSettle();
      expect(app.access.level, AccessLevel.trial);
      expect(find.text('Your free trial is on'), findsOne);
      expect(find.text(subscribe), findsNothing);
    });

    testWidgets('promises free days only to those who get them', (
      tester,
    ) async {
      await show(
        tester,
        feedWith(const OfferPage(topic: 'peace')),
        brightness: Brightness.dark,
        store: PreparedShop([noTrial]),
      );
      expect(find.text('More on peace is part of Premium'), findsOne);
      expect(find.textContaining('7 days'), findsNothing);
      expect(find.text('Renews every month until you cancel.'), findsOne);
      await shot(tester, '02_offer_topic_dark');
    });

    testWidgets('counts the free verses of a later day', (tester) async {
      await show(
        tester,
        feedWith(const OfferPage()),
        saved: {'first_day': dayNumber(now) - 4},
      );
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

    testWidgets('has a page of its own with a way back', (tester) async {
      await show(tester, const UnlockScreen());
      expect(find.text('Premium Monthly'), findsOne);
      await shot(tester, '03_unlock');
      await tester.tap(find.text('Restore purchases'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No active subscription'), findsOne);
      final opened = watchAddresses();
      await tester.tap(find.text('Terms of Use'));
      await tester.pumpAndSettle();
      expect(opened, [termsUrl]);
      await tester.tap(find.text('Privacy'));
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyScreen), findsOne);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOne);
    });

    testWidgets('restores a subscription', (tester) async {
      final store = PreparedShop([noTrial])..isOffline = true;
      final app = await show(tester, const UnlockScreen(), store: store);
      store.isOffline = false;
      store.record = Subscription(endsAt: now.add(const Duration(days: 9)));
      await tester.tap(find.text('Restore purchases'));
      await tester.pumpAndSettle();
      expect(app.access.level, AccessLevel.premium);
      expect(find.textContaining('Your subscription is active'), findsOne);
    });

    testWidgets('says what became of a purchase', (tester) async {
      final store = PreparedShop([ready])..outcome = BuyOutcome.pending;
      final app = await show(tester, const UnlockScreen(), store: store);
      await tester.tap(find.text(subscribe));
      await tester.pumpAndSettle();
      expect(find.textContaining('needs approval first'), findsOne);
      ScaffoldMessenger.of(tester.element(find.byType(UnlockScreen)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      store.outcome = BuyOutcome.cancelled;
      await tester.tap(find.text(subscribe));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      store.failure = const ShopException('The App Store did not answer.');
      await tester.tap(find.text(subscribe));
      await tester.pumpAndSettle();
      expect(find.text('The App Store did not answer.'), findsOne);
      expect(press(tester, subscribe), isNotNull);
      expect(app.access.isOpen, isFalse);
    });
  });

  group('a subscriber', () {
    testWidgets('sees when the free days end and can cancel', (tester) async {
      final app = await show(
        tester,
        const UnlockScreen(),
        before: (app) => app.access.buy(),
      );
      expect(
        find.text(
          'Everything is open and free until January 1, 2027. Then it costs '
          r'$9.99 a month until you cancel. To pay nothing, cancel at least 24 '
          'hours earlier.',
        ),
        findsOne,
      );
      await shot(tester, '04_trial_running');
      await tester.tap(find.text('Manage subscription'));
      await tester.pumpAndSettle();
      expect(app.access.willRenew, isFalse);
      expect(find.textContaining('nothing will be charged'), findsOne);
      later(7);
      app.access.timeIsUp();
      await tester.pumpAndSettle();
      expect(find.text('Premium has ended'), findsOne);
      expect(find.textContaining('You keep your 17 free verses'), findsOne);
    });

    testWidgets('sees when it renews', (tester) async {
      final end = DateTime(2027, 1, 25, 9);
      final app = await show(
        tester,
        const UnlockScreen(),
        saved: subscribedUntil(end),
        store: PreparedShop([noTrial])..record = Subscription(endsAt: end),
      );
      expect(find.text('You have Premium'), findsOne);
      expect(
        find.text(
          'Everything is open. Your subscription renews on January 25, 2027 '
          r'for $9.99 a month.',
        ),
        findsOne,
      );
      await shot(tester, '06_premium');
      await app.access.manage();
      await tester.pumpAndSettle();
      expect(find.textContaining('open until January 25, 2027'), findsOne);
    });

    testWidgets('whose time is over can subscribe again', (tester) async {
      final app = await show(
        tester,
        const UnlockScreen(),
        saved: subscribedUntil(now, willRenew: false),
        store: PreparedShop([noTrial]),
      );
      expect(find.text('Premium has ended'), findsOne);
      expect(find.textContaining('7 days'), findsNothing);
      await shot(tester, '05_ended');
      await tester.tap(find.text(subscribe));
      await tester.pumpAndSettle();
      expect(app.access.isOpen, isTrue);
    });

    testWidgets('hears about a failed payment', (tester) async {
      final app = await show(
        tester,
        const UnlockScreen(),
        saved: subscribedUntil(now),
        store: PreparedShop([noTrial]),
      );
      expect(find.textContaining('We could not check'), findsOne);
      Future<void> change({DateTime? grace}) async {
        await tester.runAsync(
          () => app.shop.change(
            Subscription(
              endsAt: now,
              needsPayment: true,
              graceEndsAt: grace,
              isOver: grace == null,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await change(grace: now.add(const Duration(days: 16)));
      expect(find.textContaining('until January 10, 2027'), findsOne);
      await change();
      expect(find.text('Your payment didn’t go through'), findsOne);
      expect(find.text('Manage subscription'), findsOne);
      expect(find.text(subscribe), findsNothing);
      await shot(tester, '15_payment_failed');
    });

    testWidgets('gets to Apple’s page if the sheet does not open', (
      tester,
    ) async {
      final opened = watchAddresses();
      await show(
        tester,
        const UnlockScreen(),
        saved: subscribedUntil(now.add(const Duration(days: 9))),
        store: _NoSheet(),
      );
      await tester.tap(find.text('Manage subscription'));
      await tester.pumpAndSettle();
      expect(opened, ['https://apps.apple.com/account/subscriptions']);
    });

    testWidgets('finds the way there from the settings', (tester) async {
      final app = await show(tester, const SettingsScreen());
      expect(find.text('All verses, both Bibles and more'), findsOne);
      await tester.runAsync(app.access.buy);
      await tester.pumpAndSettle();
      expect(find.text('Free until January 1'), findsOne);
      later(8);
      await tester.runAsync(() async {
        app.access.refresh();
        await pumpEventQueue();
      });
      await tester.pumpAndSettle();
      expect(find.text('Manage subscription'), findsOne);
    });
  });

  testWidgets('dates follow the country', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    expect(dayText(DateTime(2027, 1, 25)), 'January 25, 2027');
    tester.platformDispatcher.localeTestValue = const Locale('en', 'GB');
    expect(dayText(DateTime(2027, 1, 25)), '25 January 2027');
    expect(dayText(DateTime(2027, 1, 25), withYear: false), '25 January');
  });

  testWidgets('a restore that ends after its page has gone is quiet', (
    tester,
  ) async {
    final store = SlowShop();
    await show(tester, const UnlockScreen(), store: store);
    await tester.tap(find.text('Restore purchases'));
    // The whole app begins again as soon as everything opens.
    await tester.pumpWidget(const SizedBox());
    store.answer.complete(true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('a missing price', () {
    testWidgets('keeps the button away until it arrives', (tester) async {
      final store = PreparedShop([silent, silent, ready]);
      final app = await show(tester, feedWith(const OfferPage()), store: store);
      expect(find.text('The App Store did not answer'), findsOne);
      expect(find.textContaining('Your free verses stay open'), findsOne);
      expect(find.textContaining('Subscribe'), findsNothing);
      expect(app.state.feed(allTopics), hasLength(10));
      await shot(tester, '07_no_answer');

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(store.asked, 2);
      expect(find.text('Try again'), findsOne);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsNothing);
      expect(press(tester, subscribe), isNotNull);
    });

    testWidgets('is asked for again by hand and on return', (tester) async {
      final store = PreparedShop([
        for (var i = 0; i < 6; i++) notYet,
        silent,
        ready,
        silent,
      ]);
      final app = await show(tester, const UnlockScreen(), store: store);
      expect(find.text('Premium is not on sale yet'), findsOne);
      expect(find.text('Not offered yet: premium_monthly'), findsOne);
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
      app.access.refresh();
      await tester.pumpAndSettle();
      expect(find.text('The App Store did not answer'), findsOne);
      app.access.refresh();
      await tester.pumpAndSettle();
      expect(find.text(subscribe), findsOne);
      // Once it is there, it stays without internet.
      app.access.refresh();
      await tester.pumpAndSettle();
      expect(find.text(subscribe), findsOne);
    });

    testWidgets('shows the page with the button off while loading', (
      tester,
    ) async {
      final app = await show(tester, const SizedBox());
      app.access.prices.offer = null;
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
      expect(press(tester, 'Subscribe'), isNull);
      expect(find.text('Getting the price…'), findsOne);
      await shot(tester, '09_loading');
      await tester.pumpAndSettle();
      expect(press(tester, subscribe), isNotNull);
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
      expect(find.text('John 15 is in Premium'), findsOne);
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
      expect(find.text('John 4 is in Premium'), findsOne);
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
      expect(find.text('Genesis 1 is in Premium'), findsOne);
      expect(find.textContaining('In the beginning'), findsNothing);
      expect(app.state.readingPlace, (book: 'JHN', chapter: 14));
      await tester.tap(find.text(subscribe));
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
    expect(find.text('Saving wallpapers is in Premium'), findsOne);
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
    await tester.tap(find.text('Premium'));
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
      'interval': const WidgetIntervalScreen(),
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
