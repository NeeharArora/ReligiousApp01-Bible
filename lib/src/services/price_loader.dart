import 'dart:async';

import 'package:flutter/foundation.dart';

import 'shop.dart';

/// Gets the price from the store. If it doesn't arrive, it asks again by
/// itself a few times, and whenever the app comes back to the front.
/// All purchase screens share one, so Apple is asked only once.
class PriceLoader extends ChangeNotifier {
  PriceLoader(this._shop);

  final Shop _shop;

  static const pauses = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 45),
  ];

  /// The last answer, or null while the first one is on its way.
  Offer? offer;

  /// Whether a tap on "Try again" is being answered.
  bool isRetrying = false;

  Timer? _next;
  int _tries = 0;
  bool _asking = false;

  /// Called by a screen that shows the price.
  Future<void> load() async {
    if (_next == null && offer?.isComplete != true) await _start();
  }

  /// Called when the app returns to the front or the subscription changes,
  /// because the price and the free trial may be different now.
  Future<void> refresh() async {
    if (offer != null) await _start();
  }

  /// Called by "Try again".
  Future<void> retry() async {
    isRetrying = true;
    notifyListeners();
    await _start();
  }

  Future<void> _start() async {
    _tries = 0;
    await _ask();
  }

  Future<void> _ask() async {
    _next?.cancel();
    _next = null;
    if (_asking) return;
    _asking = true;
    final Offer answer;
    try {
      answer = await _shop.offer();
    } finally {
      _asking = false;
    }
    isRetrying = false;
    // A price that has arrived once stays when Apple can't be asked again.
    if (answer.problem == OfferProblem.noAnswer && offer?.isComplete == true) {
      return;
    }
    offer = answer;
    if (!answer.isComplete && _tries < pauses.length) {
      _next = Timer(pauses[_tries++], _ask);
    }
    notifyListeners();
  }
}
