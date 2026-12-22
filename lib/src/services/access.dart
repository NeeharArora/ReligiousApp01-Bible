import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop.dart';
import 'trial_memory.dart';

const trialLength = Duration(days: 7);

enum AccessLevel {
  /// The trial has not been accepted yet. Only today's verse is open.
  notStarted,

  /// The 7 free days are running and everything is open.
  trial,

  /// The free days are over and the app is locked.
  ended,

  /// The one-time fee has been paid.
  unlocked,
}

/// Decides what is open, from what Apple's store reports: everything for 7 days
/// once the free trial is accepted, and for good once the fee is paid.
class Access extends ChangeNotifier {
  Access(this._prefs, this.shop, this._memory, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    shop.onPurchase = _record;
  }

  static const _trialKey = 'trial_started_at';
  static const _unlockedKey = 'unlocked';

  final SharedPreferences _prefs;
  final Shop shop;
  final TrialMemory _memory;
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
        // The earliest known date counts, so accepting the trial again after
        // a new installation cannot make it longer.
        final kept = await _memory.rememberOr(purchase.date);
        final start = kept.isBefore(purchase.date) ? kept : purchase.date;
        final date = start.millisecondsSinceEpoch;
        final known = _prefs.getInt(_trialKey);
        if (known == null || date < known) await _prefs.setInt(_trialKey, date);
      case ShopProduct.unlock:
        await _prefs.setBool(_unlockedKey, true);
    }
    notifyListeners();
  }
}
