import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

/// Must match the App Group in both `.entitlements` files and in
/// `VerseWidget.swift`.
const appGroup = 'group.com.dailybible4u.app';

/// What the Home Screen and Lock Screen widgets need to know from the app.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.bible,
    required this.bibleLabel,
    required this.theme,
    required this.topic,
    required this.interval,
    required this.usesWholeBible,
    this.downloadedTexts,
  });

  final String bible;
  final String bibleLabel;
  final String theme;
  final String topic;

  /// How many minutes each verse stays.
  final int interval;

  /// Whether the verses come from the whole Bible or from the picked ones.
  final bool usesWholeBible;

  /// Verse texts by id, for a Bible that is not built into the widget.
  final Map<String, String>? downloadedTexts;
}

abstract class WidgetBridge {
  Future<void> publish(WidgetSnapshot state);

  /// Ids of verses the person tapped on the widget.
  Stream<String> get openedVerses;
}

class HomeScreenWidgetBridge implements WidgetBridge {
  bool _ready = false;

  Future<void> _prepare() async {
    if (_ready) return;
    await HomeWidget.setAppGroupId(appGroup);
    _ready = true;
  }

  @override
  Future<void> publish(WidgetSnapshot state) async {
    try {
      await _publish(state);
    } on PlatformException catch (e) {
      // Without a shared App Group the widget still shows a verse.
      debugPrint('Widget not updated: $e');
    }
  }

  Future<void> _publish(WidgetSnapshot state) async {
    await _prepare();
    final texts = state.downloadedTexts;
    await Future.wait([
      HomeWidget.saveWidgetData('bible', state.bible),
      HomeWidget.saveWidgetData('bible_label', state.bibleLabel),
      HomeWidget.saveWidgetData('theme', state.theme),
      HomeWidget.saveWidgetData('topic', state.topic),
      HomeWidget.saveWidgetData('interval', state.interval),
      HomeWidget.saveWidgetData(
        'verses',
        state.usesWholeBible ? 'whole' : 'picked',
      ),
      HomeWidget.saveWidgetData<String>(
        'texts',
        texts == null ? null : jsonEncode(texts),
      ),
    ]);
    // Kept by versions before 1.5.0, when only some verses were free.
    for (final old in ['open_until', 'first_day', 'free_count']) {
      await HomeWidget.saveWidgetData<String>(old, null);
    }
    await HomeWidget.updateWidget(iOSName: 'VerseWidget');
  }

  @override
  Stream<String> get openedVerses async* {
    await _prepare();
    final first = _verseId(await HomeWidget.initiallyLaunchedFromHomeWidget());
    if (first != null) yield first;
    yield* HomeWidget.widgetClicked
        .map(_verseId)
        .where((id) => id != null)
        .cast<String>();
  }

  static String? _verseId(Uri? uri) => uri?.queryParameters['id'];
}
