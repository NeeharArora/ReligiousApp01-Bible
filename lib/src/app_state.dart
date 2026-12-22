import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/bible.dart';
import 'data/books.dart';
import 'data/content.dart';
import 'services/access.dart';
import 'services/bible_store.dart';
import 'services/widget_bridge.dart';
import 'ui/card_theme.dart';

const allTopics = 'all';

/// The person's choices, plus the content they lead to.
class AppState extends ChangeNotifier {
  AppState({
    required this._prefs,
    required this.verses,
    required this.bibles,
    required this.access,
    required this.widgets,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    access.addListener(_accessChanged);
  }

  final SharedPreferences _prefs;
  final List<Verse> verses;
  final BibleStore bibles;
  final Access access;
  final WidgetBridge widgets;
  final DateTime Function() _clock;

  Bible? _bible;
  Bible? _fallback;
  int _bibleRequest = 0;
  final _downloads = <String, double>{};

  String get topic => _prefs.getString('topic') ?? allTopics;

  /// The id of a palette or of a single color.
  String get color {
    final id = _prefs.getString('theme');
    return isColorChoice(id) ? id! : cardPalettes.first.id;
  }

  /// The color and shape of a verse's card.
  ({VerseCardTheme theme, Motif motif}) lookOf(Verse v) {
    final inTopic = _pool.indexOf(v);
    final position = inTopic < 0 ? verses.indexOf(v) : inTopic;
    return (
      theme: themeAt(color, position),
      motif: Motif.values[position % Motif.values.length],
    );
  }

  /// The color for screens that show no particular verse.
  VerseCardTheme get theme => lookOf(dailyVerse).theme;

  BibleInfo get bible {
    final info = bibleInfo(_prefs.getString('bible') ?? defaultBibleId);
    return bibles.isInstalled(info) ? info : bibleInfo(defaultBibleId);
  }

  Verse get dailyVerse => verses[dailyIndex(_clock(), verses.length)];

  /// The verses of the chosen topic, or all of them.
  List<Verse> get _pool => topic == allTopics || !access.isOpen
      ? verses
      : verses.where((v) => v.topic == topic).toList();

  /// The cards to swipe through: today's verse first, then the rest.
  List<Verse> get deck {
    final daily = dailyVerse;
    if (!access.isOpen) return [daily];
    final pool = _pool;
    final start = pool.indexOf(daily);
    if (start < 0) return pool;
    return [...pool.skip(start), ...pool.take(start)];
  }

  /// The text for a verse's card and the Bible it came from.
  ({String text, BibleInfo source}) textOf(Verse v) {
    final (:text, :source) = textAt(VersePlace(v.book, v.chapter, v.number));
    return (text: cardText(text), source: source);
  }

  /// A verse as printed. When the chosen Bible leaves it out, the default
  /// Bible fills in and is named with it.
  ({String text, BibleInfo source}) textAt(VersePlace p) {
    final moved = p.elsewhere;
    final own =
        _bible?.text(p.book, p.chapter, p.verse) ??
        (moved == null
            ? null
            : _bible?.text(moved.book, moved.chapter, moved.verse));
    if (own != null) return (text: own, source: bible);
    return (
      text: _fallback?.text(p.book, p.chapter, p.verse) ?? '',
      source: bibleInfo(defaultBibleId),
    );
  }

  /// Where the chosen Bible prints a verse.
  VersePlace placeInBible(VersePlace p) {
    final moved = p.elsewhere;
    if (moved == null || _bible?.text(p.book, p.chapter, p.verse) != null) {
      return p;
    }
    return moved;
  }

  /// The chosen Bible, to read from beginning to end.
  Bible get openBible => _bible!;

  /// The card for a place in the Bible, when there is one.
  Verse? cardAt(VersePlace p) {
    for (final v in verses) {
      if (v.id == p.id) return v;
    }
    return null;
  }

  /// Saved verses, the newest first. They are kept only on the phone.
  List<VersePlace> get saved => [
    for (final id in _savedIds.reversed) ?VersePlace.tryParse(id),
  ];

  List<String> get _savedIds => _prefs.getStringList('saved') ?? const [];

  bool isSaved(String id) => _savedIds.contains(id);

  Future<void> toggleSaved(String id) async {
    final ids = _savedIds;
    await _prefs.setStringList('saved', [
      ...ids.where((other) => other != id),
      if (!ids.contains(id)) id,
    ]);
    notifyListeners();
  }

  /// The chapter that was open last.
  ({String book, int chapter}) get readingPlace {
    final place = VersePlace.tryParse('${_prefs.getString('reading')}-1');
    return place == null
        ? (book: 'JHN', chapter: 1)
        : (book: place.book, chapter: place.chapter);
  }

  Future<void> setReadingPlace(String book, int chapter) =>
      _prefs.setString('reading', '$book-$chapter');

  Future<void> start() => setBible(bible);

  Future<void> _set(String key, String value) async {
    await _prefs.setString(key, value);
    notifyListeners();
    await _publish();
  }

  Future<void> setTopic(String value) => _set('topic', value);
  Future<void> setColor(String id) => _set('theme', id);

  Future<void> setBible(BibleInfo info) async {
    // Loading takes a moment. If another Bible is chosen meanwhile, that later
    // choice counts, and the text and its name always change together.
    final request = ++_bibleRequest;
    var chosen = info;
    final fallback = _fallback ??= await bibles.load(defaultBibleId);
    var loaded = fallback;
    if (info.id != defaultBibleId) {
      try {
        loaded = await bibles.load(info.id);
      } on Exception {
        // An unreadable download is removed, so the default Bible takes over.
        if (!info.isBuiltIn) await bibles.remove(info);
        chosen = bibleInfo(defaultBibleId);
      }
    }
    if (request != _bibleRequest) return;
    _bible = loaded;
    await _prefs.setString('bible', chosen.id);
    notifyListeners();
    await _publish();
  }

  /// Progress from 0 to 1 while a Bible is downloading, otherwise null.
  double? downloadProgress(BibleInfo info) => _downloads[info.id];

  Future<void> downloadBible(BibleInfo info) async {
    if (_downloads.containsKey(info.id)) return;
    _downloads[info.id] = 0;
    notifyListeners();
    try {
      await bibles.download(
        info,
        onProgress: (p) {
          _downloads[info.id] = p;
          notifyListeners();
        },
      );
    } finally {
      _downloads.remove(info.id);
      notifyListeners();
    }
  }

  Future<void> removeBible(BibleInfo info) async {
    final wasChosen = bible.id == info.id;
    await bibles.remove(info);
    if (wasChosen) {
      await setBible(bibleInfo(defaultBibleId));
    } else {
      notifyListeners();
    }
  }

  void _accessChanged() {
    notifyListeners();
    unawaited(_publish());
  }

  Future<void> _publish() => widgets.publish(
    WidgetSnapshot(
      bible: bible.id,
      bibleLabel: bible.abbreviation,
      theme: color,
      topic: topic,
      dailyOnly: access.level == AccessLevel.notStarted,
      openUntil: access.level == AccessLevel.unlocked
          ? null
          : access.trialEndsAt,
      downloadedTexts: bible.isBuiltIn
          ? null
          : {for (final v in verses) v.id: textOf(v).text},
    ),
  );

  @override
  void dispose() {
    access.removeListener(_accessChanged);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
