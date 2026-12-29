import 'dart:async';

import 'package:flutter/services.dart';

/// The one thing on sale: a consumable purchase that unlocks nothing and can be
/// bought again.
const coffeeId = 'coffee';

/// The subscription that versions before 1.5.0 sold. Everything is free now, so
/// people who still have it are told to cancel it.
const oldSubscriptionId = 'premium_monthly';

class ShopException implements Exception {
  const ShopException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Why the coffee can't be bought right now.
enum OfferProblem {
  /// The App Store didn't answer, mostly for want of internet.
  noAnswer,

  /// The App Store answered, but doesn't sell it here (yet).
  notOffered,

  /// Screen Time or a manager has turned purchases off on this iPhone.
  notAllowed,
}

/// What the App Store offers at the moment.
class Offer {
  const Offer({this.price, this.problem, this.detail});

  /// Written by Apple in the person's currency.
  final String? price;
  final OfferProblem? problem;

  /// The technical reason in a few words, to pass on to us.
  final String? detail;

  bool get isComplete => price != null && problem == null;
}

enum BuyOutcome {
  bought,

  /// Someone else has to approve it first (Ask to Buy).
  pending,
  cancelled,
}

abstract class Shop {
  /// Called when something has changed at Apple while the app is open.
  void Function()? onChange;

  /// True when no real money is involved, so the screens can say so.
  bool get isSimulated;

  /// Begins to listen for changes.
  void start();

  /// Asks the store what it offers. A problem is part of the answer.
  Future<Offer> offer();

  Future<BuyOutcome> buy();

  /// Whether Apple would charge for the old subscription again. False without
  /// an answer. Never asks for a password.
  Future<bool> oldSubscriptionRenews();

  /// Opens Apple's sheet for cancelling the old subscription.
  Future<void> manage();
}

/// Talks to Apple's App Store through `AppStoreChannel` in AppDelegate.swift.
class AppStoreShop extends Shop {
  static const channel = MethodChannel('verse_app/shop');
  static const _patience = Duration(seconds: 20);

  @override
  bool get isSimulated => false;

  @override
  void start() => channel.setMethodCallHandler((call) async {
    if (call.method == 'changed') onChange?.call();
  });

  @override
  Future<Offer> offer() async {
    try {
      final data =
          await channel
              .invokeMapMethod<String, Object?>('offer', coffeeId)
              .timeout(_patience) ??
          const {};
      final price = data['price'] as String?;
      return Offer(
        price: price,
        problem: data['canPay'] == false
            ? OfferProblem.notAllowed
            : price == null
            ? OfferProblem.notOffered
            : null,
        detail: price == null ? 'Not offered yet: $coffeeId' : null,
      );
    } on TimeoutException {
      return const Offer(
        problem: OfferProblem.noAnswer,
        detail: 'No answer in 20 seconds',
      );
    } on PlatformException catch (e) {
      return Offer(
        problem: OfferProblem.noAnswer,
        detail: [e.code, ?e.message].join(': '),
      );
    }
  }

  @override
  Future<BuyOutcome> buy() async => switch (await _orExplain(
    () => channel.invokeMethod<String>('buy', coffeeId),
  )) {
    'bought' => BuyOutcome.bought,
    'pending' => BuyOutcome.pending,
    _ => BuyOutcome.cancelled,
  };

  @override
  Future<bool> oldSubscriptionRenews() async {
    try {
      return await channel
              .invokeMethod<bool>('renews', oldSubscriptionId)
              .timeout(_patience) ??
          false;
    } on TimeoutException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> manage() async {
    await _orExplain(() => channel.invokeMethod<void>('manage'));
  }

  /// Returns null if the person stopped it in Apple's window.
  static Future<T?> _orExplain<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') return null;
      throw ShopException(switch (e.code) {
        'no_answer' =>
          'The App Store did not answer. Check your internet connection and '
              'try again.',
        'not_allowed' =>
          'Purchases are off on this iPhone. You can allow them in the iPhone '
              'Settings, under Screen Time.',
        _ => 'The App Store could not finish. Please try again.',
      });
    }
  }
}

/// Stands in for the App Store in the simulator, where nothing can be bought.
/// Used only when the app is built with `--dart-define=SIMULATED_SHOP=true`.
class SimulatedShop extends Shop {
  /// Whether this "Apple" still renews the old subscription.
  bool renews = false;

  /// Set only to photograph the purchase page for Apple's reviewers.
  static const _shownPrice = String.fromEnvironment('SHOWN_PRICE');

  @override
  bool get isSimulated => _shownPrice == '';

  @override
  void start() {}

  @override
  Future<Offer> offer() async =>
      const Offer(price: _shownPrice == '' ? r'$4.99' : _shownPrice);

  @override
  Future<BuyOutcome> buy() async => BuyOutcome.bought;

  @override
  Future<bool> oldSubscriptionRenews() async => renews;

  /// Cancels at once, in place of Apple's sheet.
  @override
  Future<void> manage() async => renews = false;
}
