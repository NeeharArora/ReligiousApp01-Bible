import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'price_loader.dart';
import 'shop.dart';

/// The last known subscription is kept in the shared preferences, so that the
/// app opens at once and without internet. A test or a simulator build gets
/// Premium by setting these before the app starts:
///
/// - `premium_until` (int, milliseconds since 1970): the end of the paid
///   period, for example 30 days from now. This key alone means Premium.
/// - `premium_trial` (bool): true for the free trial.
/// - `premium_renews` (bool): false once cancelled. If missing, it renews, and
///   then everything stays open for [renewalGrace] after `premium_until`.
///
/// None of them means the free verses.
const _untilKey = 'premium_until';
const _trialKey = 'premium_trial';
const _renewsKey = 'premium_renews';
const _needsPaymentKey = 'premium_needs_payment';
const _overKey = 'premium_over';
const _graceKey = 'premium_grace_until';
const _sinceKey = 'premium_since';

/// How long Premium stays open past its end while Apple can't be asked whether
/// it has renewed.
const renewalGrace = Duration(days: 3);

enum AccessLevel {
  /// Only the free verses are open.
  free,

  /// The free period of the subscription is running and everything is open.
  trial,

  /// The subscription is paid and everything is open.
  premium,
}

/// Decides what is open, from what Apple has on record: everything while the
/// subscription runs, and otherwise the free verses, see `AppState.freeCount`.
class Access extends ChangeNotifier {
  Access(this._prefs, this.shop, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _known = _load();
    shop.onChange = () => unawaited(_check());
  }

  final SharedPreferences _prefs;
  final Shop shop;
  final DateTime Function() _clock;
  Subscription? _known;

  /// The price and what else the store offers, for every purchase screen.
  late final prices = PriceLoader(shop);

  AccessLevel get level => !isOpen
      ? AccessLevel.free
      : _known!.isTrial
      ? AccessLevel.trial
      : AccessLevel.premium;

  bool get isOpen {
    final closes = closesAt;
    return closes != null && _clock().isBefore(closes);
  }

  /// The end of the paid or free period, also when it has passed. Null if
  /// there never was one.
  DateTime? get endsAt => _known?.endsAt;

  /// Whether a new period follows at [endsAt].
  bool get willRenew => isOpen && _known!.willRenew;

  /// When only the free verses are open again, as far as is known now.
  DateTime? get closesAt {
    final known = _known;
    if (known == null || known.isOver) return null;
    if (known.needsPayment) return known.graceEndsAt ?? known.endsAt;
    return known.willRenew ? known.endsAt.add(renewalGrace) : known.endsAt;
  }

  /// Whether Premium was here before and is not any more.
  bool get hasEnded => _known != null && !isOpen;

  /// Whether Apple could not take the payment and keeps trying.
  bool get needsPayment => _known?.needsPayment ?? false;

  /// Whether the period is over without word from Apple about the next one.
  bool get isLate =>
      willRenew && !needsPayment && !_clock().isBefore(_known!.endsAt);

  /// When the person subscribed for the first time, also on another iPhone.
  DateTime? get since => _known?.since;

  /// The time until the state has to be looked at again, while it is open.
  Duration? get timeLeft {
    if (!isOpen) return null;
    final now = _clock(), ends = _known!.endsAt;
    return (now.isBefore(ends) ? ends : closesAt!).difference(now);
  }

  /// Until when the Home Screen widget may show everything. It can't ask Apple,
  /// so with a renewal ahead it gets one more period: people who pay need not
  /// open the app for it.
  DateTime? get widgetOpenUntil {
    if (!isOpen) return null;
    if (needsPayment || !_known!.willRenew) return closesAt;
    return _known!.endsAt.add(const Duration(days: 31));
  }

  /// Called when the app opens.
  Future<void> start() async {
    // From versions with a one-time purchase.
    await _prefs.remove('trial_started_at');
    await _prefs.remove('unlocked');
    shop.start();
    // Not waited for, so that the app opens at once, also without internet.
    unawaited(_check());
  }

  /// Called when the app returns to the front, because time may have run out
  /// or something may have changed at Apple.
  void refresh() {
    notifyListeners();
    unawaited(_check());
    unawaited(prices.refresh());
  }

  /// Called when [timeLeft] has run out while the app is open.
  void timeIsUp() {
    notifyListeners();
    unawaited(_check());
  }

  Future<BuyOutcome> buy() async {
    final (:outcome, :subscription) = await shop.buy();
    if (subscription != null) await _keep(subscription);
    if (outcome == BuyOutcome.bought) unawaited(_check());
    return outcome;
  }

  /// Returns false if the person stopped it.
  Future<bool> restore() async {
    if (!await shop.sync()) return false;
    await _check();
    return true;
  }

  Future<void> manage() async {
    await shop.manage();
    await _check();
  }

  Future<void> _check() async {
    final found = await shop.subscription();
    // No answer changes nothing: what is known counts until its end.
    if (found != null) await _keep(found);
  }

  Future<void> _keep(Subscription found) async {
    final before = _known;
    // An old copy must not close what was just bought or renewed.
    // But a running one replaces one that is over, as with another account.
    final replacesEnded =
        before != null &&
        before.isOver &&
        !found.isOver &&
        _clock().isBefore(found.endsAt);
    if (before != null &&
        found.endsAt.isBefore(before.endsAt) &&
        !replacesEnded) {
      return;
    }
    // Half an answer about the same period must not wipe out a whole one.
    if (before != null &&
        found.isPartial &&
        !found.isOver &&
        found.endsAt == before.endsAt) {
      return;
    }
    if (before != null && _isSame(before, found)) return;
    _known = found;
    await _save(found);
    notifyListeners();
    // The free trial is offered only once.
    unawaited(prices.refresh());
  }

  static bool _isSame(Subscription a, Subscription b) =>
      a.endsAt == b.endsAt &&
      a.willRenew == b.willRenew &&
      a.isTrial == b.isTrial &&
      a.needsPayment == b.needsPayment &&
      a.isOver == b.isOver &&
      a.graceEndsAt == b.graceEndsAt &&
      a.since == b.since;

  Subscription? _load() {
    DateTime? date(String key) => switch (_prefs.getInt(key)) {
      final millis? => DateTime.fromMillisecondsSinceEpoch(millis),
      null => null,
    };
    final until = date(_untilKey);
    if (until == null) return null;
    return Subscription(
      endsAt: until,
      willRenew: _prefs.getBool(_renewsKey) ?? true,
      isTrial: _prefs.getBool(_trialKey) ?? false,
      needsPayment: _prefs.getBool(_needsPaymentKey) ?? false,
      isOver: _prefs.getBool(_overKey) ?? false,
      graceEndsAt: date(_graceKey),
      since: date(_sinceKey),
    );
  }

  Future<void> _save(Subscription s) async {
    Future<bool> date(String key, DateTime? value) => value == null
        ? _prefs.remove(key)
        : _prefs.setInt(key, value.millisecondsSinceEpoch);
    await Future.wait([
      date(_untilKey, s.endsAt),
      date(_graceKey, s.graceEndsAt),
      date(_sinceKey, s.since),
      _prefs.setBool(_renewsKey, s.willRenew),
      _prefs.setBool(_trialKey, s.isTrial),
      _prefs.setBool(_needsPaymentKey, s.needsPayment),
      _prefs.setBool(_overKey, s.isOver),
    ]);
  }
}
