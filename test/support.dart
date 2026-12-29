import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/services/bible_store.dart';
import 'package:verse_app/src/services/coffee.dart';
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

/// Apple as the tests need it.
class TestShop extends SimulatedShop {
  /// The answers about the price, in turn, and then the last one.
  List<Offer> offers = const [Offer(price: r'$4.99')];
  int asked = 0;

  /// What the next purchase leads to.
  BuyOutcome outcome = BuyOutcome.bought;
  int bought = 0;

  /// Thrown by the next thing the person tries.
  ShopException? failure;

  @override
  Future<Offer> offer() async =>
      offers[asked < offers.length ? asked++ : offers.length - 1];

  @override
  Future<BuyOutcome> buy() async {
    if (failure case final failure?) throw failure;
    if (outcome == BuyOutcome.bought) bought++;
    return outcome;
  }

  @override
  Future<void> manage() async {
    if (failure case final failure?) throw failure;
    await super.manage();
  }
}

class TestApp {
  TestApp(this.state, this.widgets, this.shop, this.directory);
  final AppState state;
  final FakeWidgets widgets;
  final TestShop shop;

  Coffee get coffee => state.coffee;
  final Directory directory;
}

/// Read once, because it is large.
Future<List<Verse>>? _verses;
Future<WholeBible>? _whole;

DateTime now = DateTime(2026, 12, 25, 9);

Future<TestApp> makeApp({
  Map<String, Object> saved = const {},
  http.Client? client,
  String host = 'https://bibles.test',
  TestShop? store,
}) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  final directory = Directory.systemTemp.createTempSync('verse_app');
  addTearDown(() => directory.deleteSync(recursive: true));
  final shop = store ?? TestShop();
  final widgets = FakeWidgets();
  final verses = await (_verses ??= loadVerses(rootBundle));
  final state = AppState(
    prefs: prefs,
    verses: verses,
    whole: await (_whole ??= loadWholeBible(rootBundle, verses)),
    bibles: BibleStore(
      bundle: rootBundle,
      directory: directory,
      client: client,
      host: host,
    ),
    coffee: Coffee(shop)..start(),
    widgets: widgets,
    clock: () => now,
  );
  await state.start();
  return TestApp(state, widgets, shop, directory);
}

/// Only for readable pictures; the phone uses its own system font.
Future<void> loadFonts() async {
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
  for (final family in [
    'Roboto',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
  ]) {
    await sdkFont(family, [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
    ]);
  }
}
