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
    required this.dailyOnly,
    required this.openUntil,
    required this.firstDay,
    required this.freeCount,
    this.downloadedTexts,
  });

  final String bible;
  final String bibleLabel;
  final String theme;
  final String topic;

  /// How many minutes each verse stays.
  final int interval;

  /// Without Premium, the widget shows only free verses.
  final bool dailyOnly;

  /// From when only free verses are shown, unless the app says otherwise before.
  /// Null means never.
  final DateTime? openUntil;

  /// The day (since 1970) and the number that the widget counts the free
  /// verses from, so that it moves on when the app isn't opened.
  final int firstDay;
  final int freeCount;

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
    final until = state.openUntil;
    final texts = state.downloadedTexts;
    await Future.wait([
      HomeWidget.saveWidgetData('bible', state.bible),
      HomeWidget.saveWidgetData('bible_label', state.bibleLabel),
      HomeWidget.saveWidgetData('theme', state.theme),
      HomeWidget.saveWidgetData('topic', state.topic),
      HomeWidget.saveWidgetData('interval', state.interval),
      HomeWidget.saveWidgetData(
        'open_until',
        state.dailyOnly
            ? 'daily'
            : until == null
            ? 'always'
            : '${until.millisecondsSinceEpoch ~/ 1000}',
      ),
      HomeWidget.saveWidgetData('first_day', state.firstDay),
      HomeWidget.saveWidgetData('free_count', state.freeCount),
      HomeWidget.saveWidgetData<String>(
        'texts',
        texts == null ? null : jsonEncode(texts),
      ),
    ]);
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
