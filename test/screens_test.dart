import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:verse_app/src/app.dart';
import 'package:verse_app/src/data/bible.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/ui/bible_screen.dart';
import 'package:verse_app/src/ui/card_theme.dart';
import 'package:verse_app/src/ui/help_screen.dart';
import 'package:verse_app/src/ui/menu_screen.dart';
import 'package:verse_app/src/ui/settings_screen.dart';
import 'package:verse_app/src/ui/unlock_screen.dart';
import 'package:verse_app/src/ui/verse_page.dart';
import 'package:verse_app/src/ui/verse_screen.dart';
import 'package:verse_app/src/ui/wallpaper_screen.dart';
import 'package:verse_app/src/ui/widget_guide_screen.dart';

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

Map<String, Object> get bought => {'unlocked': true};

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
}
