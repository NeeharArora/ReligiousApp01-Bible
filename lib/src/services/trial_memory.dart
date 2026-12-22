import 'package:flutter/services.dart';

/// Remembers when the trial started, next to Apple's own record of it.
abstract class TrialMemory {
  /// Returns the date that was kept earlier, or keeps [start] and returns it.
  Future<DateTime> rememberOr(DateTime start);

  /// The date that was kept earlier, if there is one.
  Future<DateTime?> recall();
}

/// Uses the iPhone's Keychain, which normally outlives deleting the app, so
/// installing it again does not give another 7 days.
class KeychainTrialMemory implements TrialMemory {
  static const _channel = MethodChannel('verse_app/trial_start');

  @override
  Future<DateTime?> recall() async {
    try {
      final kept = await _channel.invokeMethod<int>('recall');
      return kept == null ? null : DateTime.fromMillisecondsSinceEpoch(kept);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<DateTime> rememberOr(DateTime start) async {
    try {
      final kept = await _channel.invokeMethod<int>(
        'rememberOr',
        start.millisecondsSinceEpoch,
      );
      return kept == null ? start : DateTime.fromMillisecondsSinceEpoch(kept);
    } on PlatformException {
      return start;
    } on MissingPluginException {
      return start;
    }
  }
}
