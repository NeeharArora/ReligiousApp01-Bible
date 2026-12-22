import Flutter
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

    // The other end is `KeychainTrialMemory` in trial_memory.dart.
    let channel = FlutterMethodChannel(
      name: "verse_app/trial_start",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      if call.method == "recall" { return result(TrialMemory.recall()) }
      guard call.method == "rememberOr", let start = call.arguments as? Int else {
        return result(FlutterMethodNotImplemented)
      }
      result(TrialMemory.remember(or: start))
    }
  }
}

/// Keeps the date the trial started, in milliseconds since 1970.
enum TrialMemory {
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "trial_start",
    kSecAttrAccount as String: "date",
  ]

  static func recall() -> Int? {
    var query = item
    query[kSecReturnData as String] = true
    var found: CFTypeRef?
    if SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
      let data = found as? Data, let text = String(data: data, encoding: .utf8),
      let date = Int(text)
    {
      return date
    }
    return nil
  }

  static func remember(or start: Int) -> Int {
    if let date = recall() { return date }
    var added = item
    added[kSecValueData as String] = Data(String(start).utf8)
    added[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(added as CFDictionary, nil)
    return start
  }
}
