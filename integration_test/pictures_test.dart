import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/main.dart' as app;

/// Walks through the app in the iPhone simulator. tool/take_pictures.sh watches
/// for the "PICTURE:" lines and photographs the screen while the app waits.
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

    Future<void> picture(String name) async {
      await settle();
      // ignore: avoid_print
      print('PICTURE:$name');
      await Future<void>.delayed(const Duration(seconds: 6));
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
  });
}
