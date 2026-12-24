import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'price_loader.dart';
import 'shop.dart';
import 'trial_memory.dart';

const trialLength = Duration(days: 7);

enum AccessLevel {
  /// The trial has not been accepted yet. The free verses are open.
  notStarted,

  /// The 7 free days are running and everything is open.
  trial,

  /// The trial is over and the app is back to the free verses.
  ended,

  /// The one-time fee has been paid.
  unlocked,
}

/// Decides what is open, from what Apple's store reports: everything for 7 days
/// once the free trial is accepted, and for good once the fee is paid. The free
/// verses stay open in any case, see `AppState.freeCount`.
class Access extends ChangeNotifier {
  Access(this._prefs, this.shop, this._memory, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    shop.onPurchase = _record;
    shop.onRefund = _takeBack;
  }

  static const _trialKey = 'trial_started_at';
  static const _unlockedKey = 'unlocked';

  final SharedPreferences _prefs;
  final Shop shop;
  final TrialMemory _memory;
  final DateTime Function() _clock;

  /// The price and what else the store offers, for every purchase screen.
  late final prices = PriceLoader(shop);

  DateTime? get trialStartedAt {
    final started = _prefs.getInt(_trialKey);
    return started == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(started);
  }

  DateTime? get trialEndsAt => trialStartedAt?.add(trialLength);

  AccessLevel get level {
    if (_prefs.getBool(_unlockedKey) ?? false) return AccessLevel.unlocked;
    final end = trialEndsAt;
    if (end == null) return AccessLevel.notStarted;
    return _clock().isBefore(end) ? AccessLevel.trial : AccessLevel.ended;
  }

  bool get isOpen =>
      level == AccessLevel.trial || level == AccessLevel.unlocked;

  /// Until only the free verses are open again, while the trial is running.
  Duration? get trialTimeLeft =>
      level == AccessLevel.trial ? trialEndsAt!.difference(_clock()) : null;

  /// Whole or part days left, so the last day still reads "1 day". Never more
  /// than the trial has, also when the iPhone's clock is behind Apple's.
  int get trialDaysLeft {
    final end = trialEndsAt;
    if (end == null || !_clock().isBefore(end)) return 0;
    final left = end.difference(_clock());
    return (left.inMinutes / (24 * 60)).ceil().clamp(1, trialLength.inDays);
  }

  /// Called when the app opens. After a new installation it brings back a
  /// trial that was used before, so that nobody is promised it twice.
  Future<void> start() async {
    if (trialEndsAt == null) {
      final kept = await _memory.recall();
      if (kept != null) {
        await _prefs.setInt(_trialKey, kept.millisecondsSinceEpoch);
      }
    }
    await shop.start();
    // Not waited for, so that the app opens at once, also without internet.
    unawaited(shop.check());
  }

  /// Called when the app returns to the front, because time may have run out
  /// or something may have been bought or refunded elsewhere.
  void refresh() {
    notifyListeners();
    unawaited(shop.check());
    unawaited(prices.refresh());
  }

  /// Called when the free days run out while the app is open.
  void timeIsUp() => notifyListeners();

  Future<void> _takeBack(ShopProduct product) async {
    if (product != ShopProduct.unlock) return;
    if (!(_prefs.getBool(_unlockedKey) ?? false)) return;
    await _prefs.setBool(_unlockedKey, false);
    notifyListeners();
  }

  Future<void> _record(ShopPurchase purchase) async {
    switch (purchase.product) {
      case ShopProduct.trial:
        // The earliest known date counts, so accepting the trial again after
        // a new installation cannot make it longer.
        final before = trialEndsAt;
        final kept = await _memory.rememberOr(purchase.date);
        final start = kept.isBefore(purchase.date) ? kept : purchase.date;
        final date = start.millisecondsSinceEpoch;
        final known = _prefs.getInt(_trialKey);
        if (known == null || date < known) await _prefs.setInt(_trialKey, date);
        if (trialEndsAt == before) return;
      case ShopProduct.unlock:
        if (_prefs.getBool(_unlockedKey) ?? false) return;
        await _prefs.setBool(_unlockedKey, true);
    }
    notifyListeners();
  }
}
