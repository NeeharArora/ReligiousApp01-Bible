import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'first_open.dart';
import 'shop.dart';

const trialLength = Duration(days: 7);

enum AccessLevel {
  /// The 7 free days are running and everything is open.
  trial,

  /// The free days are over and the app is locked.
  ended,

  /// The one-time fee has been paid.
  unlocked,
}

/// Decides whether the app is open: for 7 days from the first time it is
/// opened, and for good once the one-time fee is paid.
class Access extends ChangeNotifier {
  Access(this._prefs, this.shop, this._firstOpen, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    shop.onPurchase = _record;
  }

  static const _trialKey = 'first_opened_at';
  static const _unlockedKey = 'unlocked';

  final SharedPreferences _prefs;
  final Shop shop;
  final FirstOpen _firstOpen;
  final DateTime Function() _clock;

  /// Starts the 7 days on the very first launch, and only then.
  Future<void> start() async {
    if (_prefs.containsKey(_trialKey)) return;
    final date = await _firstOpen.rememberOr(_clock());
    await _prefs.setInt(_trialKey, date.millisecondsSinceEpoch);
  }

  DateTime get trialEndsAt =>
      DateTime.fromMillisecondsSinceEpoch(_prefs.getInt(_trialKey) ?? 0)
          .add(trialLength);

  AccessLevel get level {
    if (_prefs.getBool(_unlockedKey) ?? false) return AccessLevel.unlocked;
    return _clock().isBefore(trialEndsAt)
        ? AccessLevel.trial
        : AccessLevel.ended;
  }

  bool get isOpen => level != AccessLevel.ended;

  /// Whole or part days left, so the last day still reads "1 day".
  int get trialDaysLeft {
    final left = trialEndsAt.difference(_clock());
    return left.isNegative ? 0 : (left.inMinutes / (24 * 60)).ceil();
  }

  /// Called when the app returns to the front, because time may have run out.
  void refresh() => notifyListeners();

  Future<void> _record(ShopPurchase purchase) async {
    await _prefs.setBool(_unlockedKey, purchase.active);
    notifyListeners();
  }
}
