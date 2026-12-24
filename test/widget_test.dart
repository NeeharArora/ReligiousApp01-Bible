import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/ui/widget_guide_screen.dart';

import 'support.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  testWidgets('the guide leads a person to the widget', (tester) async {
    final app = (await tester.runAsync(makeApp))!;
    // A small iPhone with large text.
    tester.view.physicalSize = const Size(375 * 2, 667 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      AppScope(
        notifier: app.state,
        child: const MaterialApp(home: WidgetGuideScreen()),
      ),
    );
    await tester.pumpAndSettle();
    for (final part in [
      'Touch and hold an empty part',
      '2. Tap Edit',
      'On iOS 17',
      'Search for Daily Bible',
      'Not in the list?',
      'Open this app once, then restart your iPhone',
      'Add it to your Lock Screen',
      '2. Tap Customize',
      'Tap Add Widgets',
      'Tap Edit Widget',
    ]) {
      await tester.scrollUntilVisible(
        find.textContaining(part),
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }
    expect(tester.takeException(), isNull);
  });

  test('the guide, the widget and its check use the same names', () {
    final info = read('ios/VerseWidget/Info.plist');
    final widget = read('ios/VerseWidget/VerseWidget.swift');
    final check = read('tool/check_widget/WidgetGalleryTest.swift');
    expect(info, contains('<string>Daily Bible 4u</string>'));
    expect(check, contains('appName = "Daily Bible 4u"'));
    final about = RegExp(r'\.description\("(.+)"\)').firstMatch(widget)![1]!;
    expect(check, contains('staticTexts["$about"]'));
  });
}
