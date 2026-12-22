import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop.dart';

const trialLength = Duration(days: 7);

enum AccessLevel {
  /// The trial has not been started. Only the daily verse is open.
  notStarted,

  /// The 7-day trial is running and everything is open.
  trial,

  /// The trial is over. Only the daily verse is open.
  ended,

  /// The one-time fee has been paid.
  unlocked,
}

/// Decides what the person may use, from what Apple's store reports.
class Access extends ChangeNotifier {
  Access(this._prefs, this.shop, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    shop.onPurchase = _record;
  }

  static const _trialKey = 'trial_started_at';
  static const _unlockedKey = 'unlocked';

  final SharedPreferences _prefs;
  final Shop shop;
  final DateTime Function() _clock;

  DateTime? get trialEndsAt {
    final started = _prefs.getInt(_trialKey);
    if (started == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(started).add(trialLength);
  }

  AccessLevel get level {
    if (_prefs.getBool(_unlockedKey) ?? false) return AccessLevel.unlocked;
    final end = trialEndsAt;
    if (end == null) return AccessLevel.notStarted;
    return _clock().isBefore(end) ? AccessLevel.trial : AccessLevel.ended;
  }

  bool get isOpen =>
      level == AccessLevel.trial || level == AccessLevel.unlocked;

  /// Whole or part days left, so the last day still reads "1 day".
  int get trialDaysLeft {
    final end = trialEndsAt;
    if (end == null) return 0;
    final left = end.difference(_clock());
    return left.isNegative ? 0 : (left.inMinutes / (24 * 60)).ceil();
  }

  /// Called when the app returns to the front, because time may have run out.
  void refresh() => notifyListeners();

  Future<void> _record(ShopPurchase purchase) async {
    switch (purchase.product) {
      case ShopProduct.trial:
        // Apple keeps the first purchase date, so reinstalling the app or
        // restoring purchases cannot start a second trial.
        final known = _prefs.getInt(_trialKey);
        final date = purchase.date.millisecondsSinceEpoch;
        if (known == null || date < known) await _prefs.setInt(_trialKey, date);
      case ShopProduct.unlock:
        await _prefs.setBool(_unlockedKey, purchase.active);
    }
    notifyListeners();
  }
}
