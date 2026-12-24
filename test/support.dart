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

/// Apple as the tests need it. [record] is what it has about this person.
class TestShop extends SimulatedShop {
  TestShop() : super(clock: () => now);

  /// Without internet, Apple's records can't be read.
  bool isOffline = false;

  /// What the next purchase leads to.
  BuyOutcome outcome = BuyOutcome.bought;

  /// Thrown by the next thing the person tries.
  ShopException? failure;

  /// How often the person was asked for the password.
  int syncs = 0;

  @override
  Future<Subscription?> subscription() async =>
      isOffline ? null : await super.subscription();

  @override
  Future<Bought> buy() async {
    if (failure case final failure?) throw failure;
    return outcome == BuyOutcome.bought
        ? await super.buy()
        : (outcome: outcome, subscription: null);
  }

  @override
  Future<bool> sync() async {
    if (failure case final failure?) throw failure;
    syncs++;
    return true;
  }

  /// Something happens at Apple while the app is open.
  Future<void> change(Subscription changed) async {
    record = changed;
    onChange!();
    await pumpEventQueue();
  }

  Future<void> refund() => change(
    Subscription(endsAt: record!.endsAt, willRenew: false, isOver: true),
  );
}

/// What the app has kept from an earlier start.
Map<String, Object> subscribedUntil(
  DateTime end, {
  bool isTrial = false,
  bool willRenew = true,
}) => {
  'premium_until': end.millisecondsSinceEpoch,
  'premium_trial': isTrial,
  'premium_renews': willRenew,
};

class TestApp {
  TestApp(this.state, this.widgets, this.shop, this.directory);
  final AppState state;
  final FakeWidgets widgets;
  final TestShop shop;

  Access get access => state.access;
  final Directory directory;
}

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
  final access = Access(prefs, shop, clock: () => now);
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
  await access.start();
  await state.start();
  return TestApp(state, widgets, shop, directory);
}
