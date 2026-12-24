import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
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

/// Why the full app can't be bought right now.
enum OfferProblem {
  /// The App Store didn't answer, mostly for want of internet.
  noAnswer,

  /// The App Store answered, but doesn't sell the full app here (yet).
  notOffered,

  /// Screen Time or a manager has turned purchases off on this iPhone.
  notAllowed,
}

/// What the App Store offers at the moment.
class Offer {
  const Offer({this.price, this.hasTrial = false, this.problem, this.detail});

  /// The one-time price in the person's own currency.
  final String? price;
  final bool hasTrial;
  final OfferProblem? problem;

  /// The technical reason in a few words, to pass on to us.
  final String? detail;

  bool get isComplete => price != null && hasTrial && problem == null;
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

  /// Asks the store what it offers. A problem is part of the answer.
  Future<Offer> offer();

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

  /// What the plugin reports when Apple answers without any product. The
  /// other error, `storekit2_products_error`, means that asking failed.
  static const _emptyAnswer = 'storekit_no_response';

  @override
  Future<Offer> offer() async {
    try {
      final allowed = await _store.isAvailable();
      final missing = await _loadDetails().timeout(const Duration(seconds: 20));
      return Offer(
        price: _details[ShopProduct.unlock.id]?.price,
        hasTrial: _details.containsKey(ShopProduct.trial.id),
        problem: !allowed
            ? OfferProblem.notAllowed
            : missing.contains(ShopProduct.unlock)
            ? OfferProblem.notOffered
            : null,
        detail: missing.isEmpty
            ? null
            : 'Not offered yet: ${missing.map((p) => p.id).join(', ')}',
      );
    } on TimeoutException {
      return const Offer(
        problem: OfferProblem.noAnswer,
        detail: 'No answer in 20 seconds',
      );
    } on PlatformException catch (e) {
      return Offer(
        problem: OfferProblem.noAnswer,
        detail: [e.code, ?e.message].join(': '),
      );
    }
  }

  /// Asks Apple for both products at once and returns those it doesn't offer.
  /// Each arrives by itself, so a missing one doesn't hold up the other.
  Future<List<ShopProduct>> _loadDetails() async {
    List<ShopProduct> missing() => [
      for (final p in ShopProduct.values)
        if (!_details.containsKey(p.id)) p,
    ];
    if (missing().isEmpty) return const [];
    final response = await _store.queryProductDetails({
      for (final p in ShopProduct.values) p.id,
    });
    for (final d in response.productDetails) {
      _details[d.id] = d;
    }
    // The plugin returns a failure instead of throwing it.
    final error = response.error;
    if (error != null && error.code != _emptyAnswer) {
      throw PlatformException(code: error.code, message: error.message);
    }
    return missing();
  }

  @override
  Future<void> buy(ShopProduct product) async {
    if (!_details.containsKey(product.id)) await offer();
    final details = _details[product.id];
    if (details == null) {
      throw const ShopException(
        'The App Store is not available right now. Please try again later.',
      );
    }
    await _store.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
    );
  }

  /// Brings the phone's list of purchases up to date, for which Apple may ask
  /// for the password, and then reads it.
  @override
  Future<void> restore() async {
    await AppStore().sync();
    await check();
  }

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
  Future<Offer> offer() async => const Offer(
    price: _shownPrice == '' ? r'$9.99' : _shownPrice,
    hasTrial: true,
  );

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
