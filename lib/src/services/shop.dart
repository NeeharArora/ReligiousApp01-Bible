import 'dart:async';
import 'dart:convert';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

/// Product ids to create in App Store Connect. Both are non-consumable.
/// The trial must be free and named "7-day Trial" (App Store rule 3.1.1).
enum ShopProduct {
  trial('trial_7day'),
  unlock('full_unlock');

  const ShopProduct(this.id);
  final String id;
}

class ShopPurchase {
  const ShopPurchase(this.product, this.date);
  final ShopProduct product;
  final DateTime date;
}

class ShopException implements Exception {
  const ShopException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class Shop {
  Future<void> Function(ShopPurchase purchase)? onPurchase;

  /// Called when Apple has taken a purchase back, for example after a refund.
  Future<void> Function(ShopProduct product)? onRefund;

  /// Shown to the person when something they started did not finish.
  void Function(String message)? onProblem;

  /// True when no real money is involved, so the screens can say so.
  bool get isSimulated;

  Future<void> start();

  /// The unlock price in the person's own currency, or null if unknown.
  Future<String?> unlockPrice();

  Future<void> buy(ShopProduct product);

  Future<void> restore();

  /// Looks up, without asking for a password, what Apple has on record. It
  /// finds purchases after a new installation, and refunds. Without an answer
  /// from Apple nothing changes.
  Future<void> check();
}

/// What a list of Apple's transactions says about one product.
enum Standing { unknown, owned, refunded }

/// Refunded only when every purchase of the product was taken back, because a
/// person can buy it again after a refund.
Standing standingOf(Iterable<String?> transactionsAsJson) {
  var standing = Standing.unknown;
  for (final json in transactionsAsJson) {
    if (!isRevoked(json)) return Standing.owned;
    standing = Standing.refunded;
  }
  return standing;
}

/// Whether Apple marked this transaction as refunded or taken back.
bool isRevoked(String? transactionAsJson) {
  try {
    final data = jsonDecode(transactionAsJson ?? '');
    return data is Map && data['revocationDate'] != null;
  } on FormatException {
    return false;
  }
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
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // A refund also arrives here, as a change to the old purchase.
          if (isRevoked(p.verificationData.localVerificationData)) {
            await check();
            break;
          }
          for (final product in ShopProduct.values) {
            if (product.id != p.productID) continue;
            final millis = int.tryParse(p.transactionDate ?? '');
            final date = millis == null
                ? DateTime.now()
                : DateTime.fromMillisecondsSinceEpoch(millis);
            await onPurchase?.call(ShopPurchase(product, date));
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

  @override
  Future<void> check() async {
    final List<SK2Transaction> all;
    try {
      all = await SK2Transaction.transactions();
    } on Exception {
      return;
    }
    for (final product in ShopProduct.values) {
      final own = all.where((t) => t.productId == product.id);
      switch (standingOf(own.map((t) => t.jsonRepresentation))) {
        case Standing.owned:
          for (final t in own.where((t) => !isRevoked(t.jsonRepresentation))) {
            final millis = int.tryParse(t.purchaseDate);
            if (millis == null) continue;
            final date = DateTime.fromMillisecondsSinceEpoch(millis);
            await onPurchase?.call(ShopPurchase(product, date));
          }
        case Standing.refunded:
          await onRefund?.call(product);
        case Standing.unknown:
          break;
      }
    }
  }
}

/// Stands in for the App Store until there is a paid Apple Developer account.
/// Used only when the app is built with `--dart-define=SIMULATED_SHOP=true`.
class SimulatedShop extends Shop {
  SimulatedShop({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _owned = <ShopProduct, DateTime>{};

  /// Set only to photograph the purchase screens for Apple's reviewers.
  static const _shownPrice = String.fromEnvironment('SHOWN_PRICE');

  @override
  bool get isSimulated => _shownPrice == '';

  @override
  Future<void> start() async {}

  @override
  Future<String?> unlockPrice() async =>
      _shownPrice == '' ? 'Test price' : _shownPrice;

  @override
  Future<void> buy(ShopProduct product) async {
    final date = _owned.putIfAbsent(product, _clock);
    await onPurchase?.call(ShopPurchase(product, date));
  }

  @override
  Future<void> check() => restore();

  /// For tests: what happens when Apple gives the money back.
  Future<void> refund(ShopProduct product) async {
    _owned.remove(product);
    await onRefund?.call(product);
  }

  @override
  Future<void> restore() async {
    for (final e in _owned.entries) {
      await onPurchase?.call(ShopPurchase(e.key, e.value));
    }
  }
}
