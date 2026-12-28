import 'dart:async';

import 'package:flutter/foundation.dart';

import 'price_loader.dart';
import 'shop.dart';

/// The optional thank-you, and what is left of the old subscription. Nothing in
/// the app depends on either.
class Coffee extends ChangeNotifier {
  Coffee(this.shop) : prices = PriceLoader(shop);

  final Shop shop;
  final PriceLoader prices;

  /// Whether Apple would charge for the old subscription again.
  bool subscriptionRenews = false;

  /// Begins to listen, without holding up the start of the app.
  void start() {
    shop
      ..onChange = refresh
      ..start();
    refresh();
  }

  /// Asks Apple again: at the start, when the app returns to the front and when
  /// Apple reports a change.
  void refresh() {
    unawaited(prices.refresh());
    unawaited(_check());
  }

  Future<void> _check() async {
    final renews = await shop.oldSubscriptionRenews();
    if (renews == subscriptionRenews) return;
    subscriptionRenews = renews;
    notifyListeners();
  }

  /// Opens Apple's sheet, then looks whether the subscription was cancelled.
  Future<void> manage() async {
    await shop.manage();
    await _check();
  }
}
