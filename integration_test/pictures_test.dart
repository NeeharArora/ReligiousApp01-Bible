import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/main.dart' as app;

/// Walks through the app in the iPhone simulator. At each stop the app answers
/// on port 8127 with the picture's name and waits until tool/take_pictures.sh
/// has photographed the screen and asks for `/next`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pictures for the App Store', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setBool('unlocked', true);
    await prefs.setString('topic', 'peace');
    await prefs.setString('reading', 'PSA-23');
    await prefs.setStringList('saved', ['PHP-4-13', 'PSA-23-1', 'JHN-3-16']);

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

    Future<void> back() async {
      await tester.tap(find.byType(BackButton));
      await settle();
    }

    await app.main();
    await settle();
    await picture('1-card');
    await tester.tap(find.bySemanticsLabel('Show the explanation').first);
    await picture('2-explanation');
    await tester.tap(find.text('Bible'));
    await picture('3-bible');
    await back();
    await tester.tap(find.text('Saved'));
    await picture('4-saved');
    await back();
    await tester.tap(find.text('Wallpapers'));
    await picture('5-wallpapers');
    await back();
    await tester.tap(find.byTooltip('Settings'));
    await picture('6-colors');

    // The two pictures that Apple asks for with the in-app purchases.
    Future<void> purchaseScreen(String entry, String name) async {
      runApp(const SizedBox());
      await settle();
      await app.main();
      await settle();
      await tester.tap(find.text(entry));
      await picture(name);
    }

    await prefs.clear();
    await purchaseScreen('Everything is free for 7 days', '7-trial');
    await prefs.setInt(
      'trial_started_at',
      DateTime.now().millisecondsSinceEpoch,
    );
    await purchaseScreen('7 free days left', '8-buy');
    await server.close();
  });
}
