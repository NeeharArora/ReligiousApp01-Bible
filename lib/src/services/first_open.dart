import 'package:flutter/services.dart';

/// Remembers when the app was first opened, so the free days have one start.
abstract class FirstOpen {
  /// Returns the date that was kept earlier, or keeps [now] and returns it.
  Future<DateTime> rememberOr(DateTime now);
}

/// Uses the iPhone's Keychain, which normally outlives deleting the app, so
/// installing it again does not start another 7 days.
class KeychainFirstOpen implements FirstOpen {
  static const _channel = MethodChannel('verse_app/first_open');

  @override
  Future<DateTime> rememberOr(DateTime now) async {
    try {
      final kept = await _channel.invokeMethod<int>(
        'rememberOr',
        now.millisecondsSinceEpoch,
      );
      return kept == null ? now : DateTime.fromMillisecondsSinceEpoch(kept);
    } on PlatformException {
      return now;
    } on MissingPluginException {
      return now;
    }
  }
}
