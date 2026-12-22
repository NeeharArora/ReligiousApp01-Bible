import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// Product ids to create in App Store Connect. Both are non-consumable.
/// The trial must be free and named "7-day Trial" (App Store rule 3.1.1).
enum ShopProduct {
  trial('trial_7day'),
  unlock('full_unlock');

  const ShopProduct(this.id);
  final String id;
}

class ShopPurchase {
  const ShopPurchase(this.product, this.date, {this.active = true});
  final ShopProduct product;
  final DateTime date;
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

  Future<void> buy(ShopProduct product);

  Future<void> restore();
}

/// Talks to Apple's App Store.
class AppStoreShop extends Shop {
  AppStoreShop([InAppPurchase? store]) : _injected = store;

  final InAppPurchase? _injected;
  InAppPurchase get _store => _injected ?? InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _updates;
  final _details = <String, ProductDetails>{};

  @override
  bool get isSimulated => false;

  @override
  Future<void> start() async {
    _updates ??= _store.purchaseStream.listen(_handle);
  }

  Future<void> _handle(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      final product = ShopProduct.values
          .where((x) => x.id == p.productID)
          .firstOrNull;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final millis = int.tryParse(p.transactionDate ?? '');
          if (product != null) {
            await onPurchase?.call(
              ShopPurchase(
                product,
                millis == null
                    ? DateTime.now()
                    : DateTime.fromMillisecondsSinceEpoch(millis),
              ),
            );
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

  Future<ProductDetails?> _find(ShopProduct product) async {
    if (!_details.containsKey(product.id)) {
      if (!await _store.isAvailable()) return null;
      final response = await _store.queryProductDetails({
        for (final p in ShopProduct.values) p.id,
      });
      for (final d in response.productDetails) {
        _details[d.id] = d;
      }
    }
    return _details[product.id];
  }

  @override
  Future<String?> unlockPrice() async =>
      (await _find(ShopProduct.unlock))?.price;

  @override
  Future<void> buy(ShopProduct product) async {
    final details = await _find(product);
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
  SimulatedShop({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _owned = <ShopProduct, DateTime>{};

  @override
  bool get isSimulated => true;

  @override
  Future<void> start() async {}

  @override
  Future<String?> unlockPrice() async => 'Test price';

  @override
  Future<void> buy(ShopProduct product) async {
    final date = _owned.putIfAbsent(product, _clock);
    await onPurchase?.call(ShopPurchase(product, date));
  }

  @override
  Future<void> restore() async {
    for (final e in _owned.entries) {
      await onPurchase?.call(ShopPurchase(e.key, e.value));
    }
  }
}
