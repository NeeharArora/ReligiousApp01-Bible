import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// The one-time fee, a non-consumable product to create in App Store Connect.
const unlockProductId = 'full_unlock';

class ShopPurchase {
  const ShopPurchase({this.active = true});
  final bool active;
}

class ShopException implements Exception {
  const ShopException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class Shop {
  Future<void> Function(ShopPurchase purchase)? onPurchase;

  /// Shown to the person when something they started did not finish.
  void Function(String message)? onProblem;

  /// True when no real money is involved, so the screens can say so.
  bool get isSimulated;

  Future<void> start();

  /// The unlock price in the person's own currency, or null if unknown.
  Future<String?> unlockPrice();

  Future<void> buyUnlock();

  Future<void> restore();
}

/// Talks to Apple's App Store.
class AppStoreShop extends Shop {
  AppStoreShop([InAppPurchase? store]) : _injected = store;

  final InAppPurchase? _injected;
  InAppPurchase get _store => _injected ?? InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _updates;
  ProductDetails? _unlock;

  @override
  bool get isSimulated => false;

  @override
  Future<void> start() async {
    _updates ??= _store.purchaseStream.listen(_handle);
  }

  Future<void> _handle(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (p.productID == unlockProductId) {
            await onPurchase?.call(const ShopPurchase());
          }
        case PurchaseStatus.error:
          onProblem?.call('The App Store could not finish. Please try again.');
        case PurchaseStatus.pending:
          onProblem?.call('Waiting for approval from the App Store.');
        case PurchaseStatus.canceled:
          break;
      }
      if (p.pendingCompletePurchase) await _store.completePurchase(p);
    }
  }

  Future<ProductDetails?> _find() async {
    if (_unlock != null) return _unlock;
    if (!await _store.isAvailable()) return null;
    final response = await _store.queryProductDetails({unlockProductId});
    return _unlock = response.productDetails.firstOrNull;
  }

  @override
  Future<String?> unlockPrice() async => (await _find())?.price;

  @override
  Future<void> buyUnlock() async {
    final details = await _find();
    if (details == null) {
      throw const ShopException(
        'The App Store is not available right now. Please try again later.',
      );
    }
    await _store.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
    );
  }

  @override
  Future<void> restore() => _store.restorePurchases();
}

/// Stands in for the App Store until there is a paid Apple Developer account.
/// Used only when the app is built with `--dart-define=SIMULATED_SHOP=true`.
class SimulatedShop extends Shop {
  bool _bought = false;

  @override
  bool get isSimulated => true;

  @override
  Future<void> start() async {}

  @override
  Future<String?> unlockPrice() async => 'Test price';

  @override
  Future<void> buyUnlock() async {
    _bought = true;
    await onPurchase?.call(const ShopPurchase());
  }

  @override
  Future<void> restore() async {
    if (_bought) await onPurchase?.call(const ShopPurchase());
  }
}
