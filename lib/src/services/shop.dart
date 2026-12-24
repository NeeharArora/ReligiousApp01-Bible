import 'dart:async';

import 'package:flutter/services.dart';

/// The one product in App Store Connect: an auto-renewing subscription. Its
/// free trial is an introductory offer on it.
const premiumId = 'premium_monthly';

class ShopException implements Exception {
  const ShopException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Why Premium can't be bought right now.
enum OfferProblem {
  /// The App Store didn't answer, mostly for want of internet.
  noAnswer,

  /// The App Store answered, but doesn't sell Premium here (yet).
  notOffered,

  /// Screen Time or a manager has turned purchases off on this iPhone.
  notAllowed,
}

/// A length of time as Apple states it.
class Period {
  const Period(this.count, this.unit);
  final int count;

  /// "day", "week", "month" or "year".
  final String unit;

  /// How long it is: "7 days", "1 month".
  String get length {
    final (n, name) = unit == 'week' ? (count * 7, 'day') : (count, unit);
    return n == 1 ? '1 $name' : '$n ${name}s';
  }

  /// What a price is for: "a month", "every 3 months".
  String get perPeriod => count == 1 ? 'a $unit' : often;

  /// How often it renews: "every month".
  String get often => count == 1 ? 'every $unit' : 'every $count ${unit}s';
}

/// What the App Store offers at the moment.
class Offer {
  const Offer({
    this.price,
    this.period = const Period(1, 'month'),
    this.trial,
    this.problem,
    this.detail,
  });

  /// The price for each [period], written by Apple in the person's currency.
  final String? price;
  final Period period;

  /// The free time before the first payment. Null if there is none, also
  /// because this person has already had it.
  final Period? trial;
  final OfferProblem? problem;

  /// The technical reason in a few words, to pass on to us.
  final String? detail;

  bool get isComplete => price != null && problem == null;
}

/// What Apple has on record about this person's subscription.
class Subscription {
  const Subscription({
    required this.endsAt,
    this.willRenew = true,
    this.isTrial = false,
    this.needsPayment = false,
    this.isOver = false,
    this.graceEndsAt,
    this.since,
    this.isPartial = false,
  });

  /// When the paid or free period ends, or renews.
  final DateTime endsAt;
  final bool willRenew;

  /// Whether this is the free period before the first payment.
  final bool isTrial;

  /// Whether Apple could not take the payment and keeps trying.
  final bool needsPayment;

  /// Whether Apple said that it is over: not renewed, refunded or taken back.
  /// An end that has merely passed says nothing without Apple's word.
  final bool isOver;

  /// Until when Apple keeps it open while it tries to take the payment.
  final DateTime? graceEndsAt;

  /// When the person subscribed for the first time.
  final DateTime? since;

  /// Whether Apple gave only the purchase, and not whether it still renews.
  final bool isPartial;
}

enum BuyOutcome {
  bought,

  /// Someone else has to approve it first (Ask to Buy).
  pending,
  cancelled,
}

typedef Bought = ({BuyOutcome outcome, Subscription? subscription});

abstract class Shop {
  /// Called when something has changed at Apple while the app is open.
  void Function()? onChange;

  /// True when no real money is involved, so the screens can say so.
  bool get isSimulated;

  /// Begins to listen for changes.
  void start();

  /// Asks the store what it offers. A problem is part of the answer.
  Future<Offer> offer();

  /// The subscription on record, or null if there is none or no answer. Never
  /// asks for a password.
  Future<Subscription?> subscription();

  Future<Bought> buy();

  /// Brings the iPhone's records up to date, for which Apple may ask for the
  /// password. Returns false if the person stopped it.
  Future<bool> sync();

  /// Opens Apple's sheet for changing or cancelling the subscription.
  Future<void> manage();
}

/// Talks to Apple's App Store through `SubscriptionStore` in AppDelegate.swift.
class AppStoreShop extends Shop {
  static const channel = MethodChannel('verse_app/subscription');
  static const _patience = Duration(seconds: 20);

  @override
  bool get isSimulated => false;

  @override
  void start() => channel.setMethodCallHandler((call) async {
    if (call.method == 'changed') onChange?.call();
  });

  Future<Map<String, Object?>?> _ask(String method) =>
      channel.invokeMapMethod<String, Object?>(method, premiumId);

  @override
  Future<Offer> offer() async {
    try {
      final data = await _ask('offer').timeout(_patience) ?? const {};
      final price = data['price'] as String?;
      return Offer(
        price: price,
        period:
            _period(data['count'], data['unit']) ?? const Period(1, 'month'),
        trial: _period(data['trialCount'], data['trialUnit']),
        problem: data['canPay'] == false
            ? OfferProblem.notAllowed
            : price == null
            ? OfferProblem.notOffered
            : null,
        detail: price == null ? 'Not offered yet: $premiumId' : null,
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

  static Period? _period(Object? count, Object? unit) =>
      count is int && unit is String ? Period(count, unit) : null;

  @override
  Future<Subscription?> subscription() async {
    try {
      return _read(await _ask('status').timeout(_patience));
    } on TimeoutException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Bought> buy() async {
    final data = await _orExplain(() => _ask('buy'));
    return switch (data?['outcome']) {
      'pending' => (outcome: BuyOutcome.pending, subscription: null),
      _ when data == null || data['outcome'] == 'cancelled' => (
        outcome: BuyOutcome.cancelled,
        subscription: null,
      ),
      _ => (outcome: BuyOutcome.bought, subscription: _read(data)),
    };
  }

  @override
  Future<bool> sync() async =>
      await _orExplain(() async {
        await channel.invokeMethod<void>('sync');
        return true;
      }) ??
      false;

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

  static Subscription? _read(Map<String, Object?>? data) {
    DateTime? date(String key) => switch (data?[key]) {
      final int millis => DateTime.fromMillisecondsSinceEpoch(millis),
      _ => null,
    };
    final ends = date('ends');
    if (data == null || ends == null) return null;
    return Subscription(
      endsAt: ends,
      willRenew: data['willRenew'] != false,
      isTrial: data['isTrial'] == true,
      needsPayment: data['needsPayment'] == true,
      isOver:
          data['isRevoked'] == true ||
          (data['isActive'] == false && _isApplesWord(ends, date('signed'))),
      graceEndsAt: date('graceEnds'),
      since: date('since'),
      isPartial: !data.containsKey('isActive'),
    );
  }

  /// Without internet the iPhone answers from an old copy. It then calls a
  /// subscription expired only because its end has passed, although Apple may
  /// have renewed it. Apple's own word is signed after the end, or comes
  /// before the end is reached.
  static bool _isApplesWord(DateTime ends, DateTime? signed) =>
      ends.isAfter(DateTime.now()) ||
      (signed != null && !signed.isBefore(ends));
}

/// Stands in for the App Store in the simulator, where nothing can be bought.
/// Used only when the app is built with `--dart-define=SIMULATED_SHOP=true`.
class SimulatedShop extends Shop {
  SimulatedShop({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// What this "Apple" has on record.
  Subscription? record;

  /// Set only to photograph the purchase screens for Apple's reviewers.
  static const _shownPrice = String.fromEnvironment('SHOWN_PRICE');

  @override
  bool get isSimulated => _shownPrice == '';

  @override
  void start() {}

  @override
  Future<Offer> offer() async => Offer(
    price: _shownPrice == '' ? r'$9.99' : _shownPrice,
    trial: record == null ? const Period(1, 'week') : null,
  );

  @override
  Future<Subscription?> subscription() async {
    var now = record;
    while (now != null &&
        now.willRenew &&
        !now.isOver &&
        !now.needsPayment &&
        !_clock().isBefore(now.endsAt)) {
      now = Subscription(endsAt: _month(now.endsAt), since: now.since);
    }
    return record = now;
  }

  static DateTime _month(DateTime from) =>
      DateTime(from.year, from.month + 1, from.day, from.hour, from.minute);

  @override
  Future<Bought> buy() async {
    final start = _clock();
    final isFirst = record == null;
    record = Subscription(
      endsAt: isFirst ? start.add(const Duration(days: 7)) : _month(start),
      isTrial: isFirst,
      since: record?.since ?? start,
    );
    return (outcome: BuyOutcome.bought, subscription: record);
  }

  @override
  Future<bool> sync() async => true;

  /// Cancels at once, in place of Apple's sheet.
  @override
  Future<void> manage() async {
    final now = record;
    if (now == null) return;
    record = Subscription(
      endsAt: now.endsAt,
      willRenew: false,
      isTrial: now.isTrial,
      since: now.since,
    );
  }
}
