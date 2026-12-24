import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/main.dart' as app;
import 'package:verse_app/src/ui/feed_screen.dart';
import 'package:verse_app/src/ui/swipe_arrow.dart';

/// What the app keeps while a subscription runs. The same keys as in
/// lib/src/services/access.dart.
const premiumUntilKey = 'premium_until', premiumIsTrialKey = 'premium_is_trial';

/// Walks through the app in the iPhone simulator. At each stop the app answers
/// on port 8127 with the picture's name and waits until tool/take_pictures.sh
/// has photographed the screen and asks for `/next`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pictures for the App Store', (tester) async {
    final prefs = await SharedPreferences.getInstance();

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8127);
    var name = '';
    var taken = Completer<void>();
    server.listen((request) async {
      if (request.uri.path == '/next') {
        name = '';
        if (!taken.isCompleted) taken.complete();
      }
      request.response.write(name);
      await request.response.close();
    });

    Future<void> picture(String next) async {
      await settle();
      taken = Completer<void>();
      name = next;
      await taken.future.timeout(const Duration(minutes: 1));
    }

    /// Opens the app again, as someone with these choices would see it.
    Future<void> reopen(Map<String, Object> choices) async {
      runApp(const SizedBox());
      await settle();
      await prefs.clear();
      for (final MapEntry(:key, :value) in choices.entries) {
        await switch (value) {
          final bool v => prefs.setBool(key, v),
          final int v => prefs.setInt(key, v),
          _ => prefs.setStringList(key, value as List<String>),
        };
      }
      await app.main();
      await settle();
    }

    Future<void> swipeUp() async {
      // Longer than half a page. A slow simulator may see no speed in it, and
      // then only the distance turns the page.
      await tester.flingFrom(
        tester.getCenter(find.byType(FeedScreen)) + const Offset(0, 250),
        const Offset(0, -600),
        1500,
      );
      await settle();
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder.hitTestable().first);
      await settle();
    }

    /// The tabs scroll, so the one to tap may be out of sight.
    Future<void> goToTab(String label) async {
      final tab = find.widgetWithText(Tab, label);
      await tester.ensureVisible(tab);
      await settle();
      await tap(tab);
    }

    final subscribed = {
      premiumUntilKey: DateTime.now()
          .add(const Duration(days: 30))
          .millisecondsSinceEpoch,
      premiumIsTrialKey: false,
    };

    // The free verses open in a fixed order: John 14:27, then Psalm 23:1.
    await reopen({SwipeLessons.nudgedKey: true});
    await picture('1-verse');
    await swipeUp();
    await picture('2-next-verse');
    await tap(find.text('Tap to read more'));
    await picture('3-bible');

    await reopen({
      ...subscribed,
      // Someone who knows how to swipe sees only the small arrow.
      SwipeLessons.turnsKey: SwipeLessons.enough,
      'saved': ['PHP-4-13', 'JHN-3-16'],
    });
    await goToTab('Strength');
    await swipeUp();
    await swipeUp();
    await picture('4-topics');
    await goToTab('Menu');
    await picture('5-menu');
    await tap(find.text('Wallpapers'));
    await picture('6-wallpapers');

    // For App Review: the purchase page before and while subscribed.
    await reopen({});
    await goToTab('Menu');
    await tap(find.byKey(const ValueKey('trial')));
    await picture('7-premium');
    await reopen(subscribed);
    await goToTab('Menu');
    await tap(find.byKey(const ValueKey('trial')));
    await picture('8-subscribed');
    await server.close();
  });
}
