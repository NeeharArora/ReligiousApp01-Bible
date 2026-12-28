import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/services/coffee.dart';
import 'package:verse_app/src/services/shop.dart';
import 'package:verse_app/src/ui/bible_screen.dart';
import 'package:verse_app/src/ui/coffee_screen.dart';
import 'package:verse_app/src/ui/modules.dart';
import 'package:verse_app/src/ui/settings_screen.dart';
import 'package:verse_app/src/ui/verse_screen.dart';
import 'package:verse_app/src/ui/wallpaper_screen.dart';
import 'package:verse_app/src/ui/widget_guide_screen.dart';
import 'package:verse_app/src/ui/widget_interval_screen.dart';

import 'support.dart';

const silent = Offer(
  problem: OfferProblem.noAnswer,
  detail: 'no_answer: The Internet connection appears offline.',
);
const notYet = Offer(
  problem: OfferProblem.notOffered,
  detail: 'Not offered yet: coffee',
);
const buy = r'Buy a coffee for $4.99';

/// Shows one screen as the app would, opened from an empty page, so that it has
/// a way back.
Future<TestApp> show(
  WidgetTester tester,
  Widget screen, {
  TestShop? store,
  Size size = const Size(393, 852),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 118, bottom: 68);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final app = (await tester.runAsync(() => makeApp(store: store)))!;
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

/// Run with `--update-goldens` to refresh the pictures in test/shots.
Future<void> shot(WidgetTester tester, String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));

Future<void> press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() => now = DateTime(2026, 12, 25, 9));

  testWidgets('a coffee is bought, and another one', (tester) async {
    final app = await show(tester, const CoffeeScreen());
    expect(find.textContaining('doesn’t unlock anything'), findsOne);
    await shot(tester, '30_coffee');
    await press(tester, buy);
    expect(app.shop.bought, 1);
    expect(find.text('Thank you!'), findsOne);
    await shot(tester, '31_thanks');
    await press(tester, r'Buy another for $4.99');
    expect(app.shop.bought, 2);
    await press(tester, 'Back to the verses');
    expect(find.text('Home'), findsOne);
  });

  testWidgets('a purchase that does not happen says no thanks', (tester) async {
    final store = TestShop()..outcome = BuyOutcome.cancelled;
    await show(tester, const CoffeeScreen(), store: store);
    await press(tester, buy);
    expect(find.text(buy), findsOne);
    expect(find.byType(SnackBar), findsNothing);

    store.failure = const ShopException('The App Store could not finish.');
    await press(tester, buy);
    expect(find.text('The App Store could not finish.'), findsOne);
    expect(find.text('Thank you!'), findsNothing);

    store
      ..failure = null
      ..outcome = BuyOutcome.pending;
    await press(tester, buy);
    expect(find.textContaining('needs approval first'), findsOne);
    expect(find.text(buy), findsOne);
  });

  testWidgets('the price is asked for until it arrives', (tester) async {
    final store = TestShop()
      ..offers = const [silent, silent, notYet, Offer(price: '4,99 €')];
    await show(tester, const CoffeeScreen(), store: store);
    expect(find.textContaining('did not answer'), findsOne);
    expect(find.textContaining('Buy a coffee for'), findsNothing);
    await shot(tester, '32_no_answer');
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('does not offer the coffee'), findsOne);
    await press(tester, 'Try again');
    expect(find.text('Buy a coffee for 4,99 €'), findsOne);
  });

  testWidgets('a running subscription can be cancelled', (tester) async {
    final store = TestShop()..renews = true;
    final app = await show(tester, const SettingsScreen(), store: store);
    expect(find.text('Buy me a coffee'), findsOne);
    await press(tester, 'Everything is free now');
    expect(find.textContaining('Cancel it so that'), findsOne);
    expect(find.textContaining('Buy a coffee'), findsNothing);
    await shot(tester, '33_old_subscription');
    await press(tester, 'Manage subscription');
    expect(app.coffee.subscriptionRenews, isFalse);
    expect(find.text(buy), findsOne);
  });

  for (final width in [375.0, 440.0]) {
    testWidgets('the button below a verse opens the coffee, $width', (
      tester,
    ) async {
      final app = await show(
        tester,
        const SettingsScreen(),
        size: Size(width, 852),
      );
      // The longest name of a chapter.
      final verse = app.state.verses.firstWhere((v) => v.book == '1TH');
      await show(tester, VerseScreen(verse: verse), size: Size(width, 852));
      final button = find.byType(CoffeeButton);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      final name = find.textContaining('in the Bible');
      expect(tester.getSize(name).height, lessThan(24));
      expect(tester.getRect(name).right, lessThan(tester.getRect(button).left));
      expect(find.bySemanticsLabel('Buy me a coffee'), findsOne);
      await shot(tester, '35_coffee_button_${width.toInt()}');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(CoffeeScreen), findsOne);
      expect(find.byType(BibleScreen), findsNothing);
    });
  }

  testWidgets('without Apple’s sheet its web page opens', (tester) async {
    final opened = watchAddresses();
    final store = TestShop()
      ..renews = true
      ..failure = const ShopException('no window');
    await show(tester, const CoffeeScreen(isFarewell: true), store: store);
    await press(tester, 'Manage subscription');
    expect(opened, ['https://apps.apple.com/account/subscriptions']);
    expect(find.text('Everything is free now'), findsOne);
  });

  test('a change at Apple is noticed while the app is open', () async {
    final shop = TestShop();
    final coffee = Coffee(shop)..start();
    await pumpEventQueue();
    expect(coffee.subscriptionRenews, isFalse);
    shop.renews = true;
    shop.onChange!();
    await pumpEventQueue();
    expect(coffee.subscriptionRenews, isTrue);
  });

  group('the App Store channel', () {
    final asked = <MethodCall>[];
    Object? Function(MethodCall)? answer;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    setUp(() {
      asked.clear();
      messenger.setMockMethodCallHandler(AppStoreShop.channel, (call) async {
        asked.add(call);
        return answer!(call);
      });
    });
    tearDown(
      () => messenger.setMockMethodCallHandler(AppStoreShop.channel, null),
    );

    test('asks for the right products', () async {
      answer = (call) => switch (call.method) {
        'offer' => {'canPay': true, 'price': r'$4.99'},
        'buy' => 'bought',
        'renews' => true,
        _ => null,
      };
      final shop = AppStoreShop();
      final offer = await shop.offer();
      expect((offer.price, offer.isComplete), (r'$4.99', true));
      expect(await shop.buy(), BuyOutcome.bought);
      expect(await shop.oldSubscriptionRenews(), isTrue);
      await shop.manage();
      expect(
        [for (final call in asked) (call.method, call.arguments)],
        [
          ('offer', 'coffee'),
          ('buy', 'coffee'),
          ('renews', 'premium_monthly'),
          ('manage', null),
        ],
      );
    });

    test('explains what went wrong', () async {
      final shop = AppStoreShop();
      answer = (_) => {'canPay': true};
      expect((await shop.offer()).problem, OfferProblem.notOffered);
      answer = (_) => {'canPay': false, 'price': r'$4.99'};
      expect((await shop.offer()).problem, OfferProblem.notAllowed);
      answer = (_) => throw PlatformException(code: 'no_answer');
      expect((await shop.offer()).problem, OfferProblem.noAnswer);
      expect(await shop.oldSubscriptionRenews(), isFalse);
      await expectLater(shop.buy(), throwsA(isA<ShopException>()));
      answer = (_) => throw PlatformException(code: 'cancelled');
      expect(await shop.buy(), BuyOutcome.cancelled);
      answer = (_) => 'pending';
      expect(await shop.buy(), BuyOutcome.pending);
    });
  });

  testWidgets('every chapter can be opened', (tester) async {
    final app = await show(tester, const BibleScreen(book: 'GEN', chapter: 1));
    expect(find.textContaining('In the beginning'), findsOne);
    await press(tester, 'Genesis 2');
    expect(app.state.readingPlace, (book: 'GEN', chapter: 2));
  });

  group('the largest text on the smallest phone', () {
    const small = Size(375, 667);
    final screens = <String, Widget>{
      'coffee': const CoffeeScreen(),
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

    testWidgets('fits: thanks, a missing price and the farewell', (
      tester,
    ) async {
      final app = await show(
        tester,
        const CoffeeScreen(),
        size: small,
        textScale: 3.1,
      );
      await press(tester, buy);
      expect(tester.takeException(), isNull);
      expect(find.text('Thank you!'), findsOne);
      app.shop.renews = true;
      await show(
        tester,
        const CoffeeScreen(),
        size: small,
        textScale: 3.1,
        store: TestShop()..offers = const [notYet],
      );
      expect(tester.takeException(), isNull);
      await show(
        tester,
        const CoffeeScreen(isFarewell: true),
        size: small,
        textScale: 3.1,
        store: TestShop()..renews = true,
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(minutes: 2));
    });
  });

  testWidgets('dark mode', (tester) async {
    await show(tester, const CoffeeScreen(), brightness: Brightness.dark);
    await shot(tester, '34_dark_coffee');
  });
}
