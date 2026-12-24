import Flutter
import StoreKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    SubscriptionStore.connect(engineBridge.applicationRegistrar.messenger())
  }
}

/// Apple's side of the subscription. The other end is `AppStoreShop` in
/// shop.dart, which decides what the answers mean. Dates are sent in
/// milliseconds since 1970.
@MainActor
enum SubscriptionStore {
  static func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "verse_app/subscription", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      Task { await answer(call, result) }
    }
    // Both run as long as the app does. They report renewals, approvals,
    // refunds, cancellations and purchases made elsewhere.
    Task {
      for await update in Transaction.updates {
        if case .verified(let transaction) = update { await transaction.finish() }
        channel.invokeMethod("changed", arguments: nil)
      }
    }
    Task {
      for await _ in Product.SubscriptionInfo.Status.updates {
        channel.invokeMethod("changed", arguments: nil)
      }
    }
  }

  private static func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) async {
    let id = call.arguments as? String ?? ""
    do {
      switch call.method {
      case "offer":
        let found = try await offer(id)
        result(found)
      case "status":
        let found = await status(id)
        result(found)
      case "buy":
        let bought = try await buy(id)
        result(bought)
      case "sync":
        // Asks for the password of the Apple Account.
        try await AppStore.sync()
        result(nil)
      case "manage":
        // Without a window there is nothing to show the sheet on.
        guard let scene = currentScene else { throw StoreKitError.unknown }
        try await AppStore.showManageSubscriptions(in: scene)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(
        FlutterError(code: code(of: error), message: error.localizedDescription, details: nil))
    }
  }

  private static func code(of error: Error) -> String {
    if let error = error as? StoreKitError {
      switch error {
      case .userCancelled: return "cancelled"
      case .networkError: return "no_answer"
      default: return "failed"
      }
    }
    if let error = error as? Product.PurchaseError, case .purchaseNotAllowed = error {
      return "not_allowed"
    }
    return "failed"
  }

  /// The price, and the free trial if this person can still have it. Without a
  /// price the App Store does not offer the subscription.
  private static func offer(_ id: String) async throws -> [String: Any] {
    var offer: [String: Any] = ["canPay": AppStore.canMakePayments]
    let products = try await Product.products(for: [id])
    guard let product = products.first, let plan = product.subscription else { return offer }
    offer["price"] = product.displayPrice
    offer["unit"] = name(plan.subscriptionPeriod.unit)
    offer["count"] = plan.subscriptionPeriod.value
    // Apple calls people eligible even when there is no trial.
    let isEligible = await plan.isEligibleForIntroOffer
    if isEligible, let trial = plan.introductoryOffer, trial.paymentMode == .freeTrial {
      offer["trialUnit"] = name(trial.period.unit)
      offer["trialCount"] = trial.period.value * trial.periodCount
    }
    return offer
  }

  private static func name(_ unit: Product.SubscriptionPeriod.Unit) -> String {
    switch unit {
    case .day: return "day"
    case .week: return "week"
    case .month: return "month"
    case .year: return "year"
    @unknown default: return "month"
    }
  }

  /// The subscription as Apple has it on record, or nil if there is none. The
  /// iPhone keeps a copy, so this also answers without internet.
  private static func status(_ id: String) async -> [String: Any]? {
    guard case .verified(let latest)? = await Transaction.latest(for: id) else { return nil }
    var all: [Product.SubscriptionInfo.Status] = []
    if let group = latest.subscriptionGroupID {
      // Without this answer, the transaction alone still has the dates.
      all = (try? await Product.SubscriptionInfo.status(for: group)) ?? []
    }
    guard let status = all.first(where: { isActive($0) }) ?? all.first,
      case .verified(let transaction) = status.transaction,
      case .verified(let renewal) = status.renewalInfo,
      // Right after a purchase the status can be older than the transaction.
      (transaction.expirationDate ?? .distantPast) >= (latest.expirationDate ?? .distantPast),
      var answer = about(transaction)
    else { return about(latest) }
    if status.state == .revoked { answer["isRevoked"] = true }
    answer["isActive"] = isActive(status)
    answer["willRenew"] = renewal.willAutoRenew
    answer["needsPayment"] =
      status.state == .inGracePeriod || status.state == .inBillingRetryPeriod
    answer["signed"] = millis(renewal.signedDate)
    if let grace = renewal.gracePeriodExpirationDate { answer["graceEnds"] = millis(grace) }
    return answer
  }

  private static func isActive(_ status: Product.SubscriptionInfo.Status) -> Bool {
    return status.state == .subscribed || status.state == .inGracePeriod
  }

  private static func about(_ transaction: Transaction) -> [String: Any]? {
    guard let end = transaction.expirationDate else { return nil }
    let isTrial: Bool
    if #available(iOS 17.2, *) {
      isTrial = transaction.offer?.type == .introductory
    } else {
      isTrial = transaction.offerType == .introductory
    }
    return [
      "ends": millis(end),
      "since": millis(transaction.originalPurchaseDate),
      "isTrial": isTrial,
      "isRevoked": transaction.revocationDate != nil,
    ]
  }

  private static func buy(_ id: String) async throws -> [String: Any]? {
    let products = try await Product.products(for: [id])
    guard let product = products.first else { throw Product.PurchaseError.productUnavailable }
    guard let scene = currentScene else { throw StoreKitError.unknown }
    switch try await product.purchase(confirmIn: scene) {
    case .success(let verification):
      // Throws if Apple's signature is wrong.
      let transaction = try verification.payloadValue
      await transaction.finish()
      return about(transaction)
    case .pending:
      return ["outcome": "pending"]
    case .userCancelled:
      return ["outcome": "cancelled"]
    @unknown default:
      return ["outcome": "cancelled"]
    }
  }

  /// The window that Apple's own sheets open on.
  private static var currentScene: UIWindowScene? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
  }

  private static func millis(_ date: Date) -> Int {
    return Int(date.timeIntervalSince1970 * 1000)
  }
}
