import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/services/access.dart';
import 'package:verse_app/src/services/bible_store.dart';
import 'package:verse_app/src/services/first_open.dart';
import 'package:verse_app/src/services/shop.dart';
import 'package:verse_app/src/services/widget_bridge.dart';

class FakeWidgets implements WidgetBridge {
  final published = <WidgetSnapshot>[];
  final opened = StreamController<String>.broadcast();
  @override
  Future<void> publish(WidgetSnapshot state) async => published.add(state);
  @override
  Stream<String> get openedVerses => opened.stream;
}

/// Stands in for the Keychain, which outlives the app.
class FakeFirstOpen implements FirstOpen {
  DateTime? kept;
  @override
  Future<DateTime> rememberOr(DateTime now) async => kept ??= now;
}

class TestApp {
  TestApp(this.state, this.widgets, this.shop, this.directory);
  final AppState state;
  final FakeWidgets widgets;
  final SimulatedShop shop;
  final Directory directory;
}

DateTime now = DateTime(2026, 12, 25, 9);

Future<TestApp> makeApp({
  Map<String, Object> saved = const {},
  http.Client? client,
  String host = 'https://bibles.test',
  FirstOpen? firstOpen,
}) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  final directory = Directory.systemTemp.createTempSync('verse_app');
  addTearDown(() => directory.deleteSync(recursive: true));
  final shop = SimulatedShop();
  final access = Access(
    prefs,
    shop,
    firstOpen ?? FakeFirstOpen(),
    clock: () => now,
  );
  await access.start();
  final widgets = FakeWidgets();
  final state = AppState(
    prefs: prefs,
    verses: await loadVerses(rootBundle),
    bibles: BibleStore(
      bundle: rootBundle,
      directory: directory,
      client: client,
      host: host,
    ),
    access: access,
    widgets: widgets,
    clock: () => now,
  );
  await state.start();
  return TestApp(state, widgets, shop, directory);
}
