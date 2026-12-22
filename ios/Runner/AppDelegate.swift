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

    // The other end is `KeychainFirstOpen` in first_open.dart.
    let channel = FlutterMethodChannel(
      name: "verse_app/first_open",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "rememberOr", let now = call.arguments as? Int else {
        return result(FlutterMethodNotImplemented)
      }
      result(FirstOpen.remember(or: now))
    }
  }
}

/// Keeps the date of the first launch, in milliseconds since 1970.
enum FirstOpen {
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "first_open",
    kSecAttrAccount as String: "date",
  ]

  static func remember(or now: Int) -> Int {
    var query = item
    query[kSecReturnData as String] = true
    var found: CFTypeRef?
    if SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
      let data = found as? Data, let text = String(data: data, encoding: .utf8),
      let date = Int(text)
    {
      return date
    }
    var added = item
    added[kSecValueData as String] = Data(String(now).utf8)
    added[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(added as CFDictionary, nil)
    return now
  }
}
