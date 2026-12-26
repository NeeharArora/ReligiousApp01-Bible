import 'dart:async';
import 'dart:math';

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

/// How many minutes a verse stays in the widgets, until the person chooses.
/// `VerseWidget.swift` has the same numbers.
const usualInterval = 60;
const wholeDay = 1440;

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

  /// The id of a palette or of a single color.
  String get color {
    final id = _prefs.getString('theme');
    return isColorChoice(id) ? id! : cardPalettes.first.id;
  }

  /// The color and shape of a verse, in turn within the list it is shown in.
  ({VerseCardTheme theme, Motif motif}) lookOf(
    Verse v, {
    String topic = allTopics,
  }) {
    final position = access.isOpen
        ? _inTopic(topic).indexOf(v)
        : _byRank(topic).indexOf(v);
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

  /// How many verses are free today: ten on the first day, then one more
  /// every day. They stay free, also after Premium has ended.
  int get freeCount => min(verses.length, _opened);

  /// The free verses since the first day, also counting on after the last one.
  /// The highest number is kept, so a clock that is set back takes nothing away.
  int get _opened => max(
    _prefs.getInt('free_count') ?? freeAtStart,
    freeAtStart + max(0, dayNumber(_clock()) - _firstDay),
  );

  /// The day the app was first opened. After a new installation, Apple still
  /// knows the day the person subscribed first, and that counts instead.
  int get _firstDay {
    final since = access.since;
    return since == null ? _firstOpened : min(_firstOpened, dayNumber(since));
  }

  int get _firstOpened {
    final today = dayNumber(_clock());
    final first = _prefs.getInt('first_day');
    // Traveling moves the date back by one day at most. If the first day lies
    // further ahead, the clock was wrong then, and counting starts today.
    return first == null || first > today + 1 ? today : first;
  }

  /// Keeps the first day and the number of free verses.
  Future<void> _countFreeVerses() async {
    final first = _firstOpened;
    final opened = _opened;
    if (first != _prefs.getInt('first_day')) {
      await _prefs.setInt('first_day', first);
    }
    if (opened != _prefs.getInt('free_count')) {
      await _prefs.setInt('free_count', opened);
    }
  }

  /// Whether a verse may be read now, with its explanation.
  bool canOpen(Verse v) => access.isOpen || v.freeRank < freeCount;

  /// Whether a chapter may be read now. The chapter around each free verse is
  /// free too.
  bool canReadChapter(String book, int chapter) =>
      access.isOpen ||
      verses.any((v) => v.book == book && v.chapter == chapter && canOpen(v));

  /// Today's verse. Before everything is open, it is the verse that became
  /// free last. `VerseWidget.swift` has the same rule. Change both together.
  Verse get dailyVerse {
    final opened = _opened;
    if (access.isOpen || opened > verses.length) {
      return verses[dailyIndex(_clock(), verses.length)];
    }
    final rank = opened == freeAtStart ? 0 : opened - 1;
    return verses.firstWhere((v) => v.freeRank == rank);
  }

  List<Verse> _inTopic(String topic) => topic == allTopics
      ? verses
      : verses.where((v) => v.topic == topic).toList();

  /// A topic's verses in the order in which they become free.
  List<Verse> _byRank(String topic) =>
      [..._inTopic(topic)]..sort((a, b) => a.freeRank - b.freeRank);

  /// The verses to swipe through in a topic, or in all of them: today's verse
  /// first, then the rest. Holds only free verses until everything is open:
  /// in their prepared order on the first day, and later the newest first.
  List<Verse> feed(String topic) {
    var pool = _inTopic(topic);
    if (!access.isOpen) {
      pool = _byRank(topic).where(canOpen).toList();
      if (freeCount > freeAtStart) pool = pool.reversed.toList();
    }
    final start = max(0, pool.indexOf(dailyVerse));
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

  /// The chapter that was open last. If it isn't readable now, the chapter of
  /// today's verse.
  ({String book, int chapter}) get readingPlace {
    final place = VersePlace.tryParse('${_prefs.getString('reading')}-1');
    final (book, chapter) = place == null
        ? ('JHN', 1)
        : (place.book, place.chapter);
    if (canReadChapter(book, chapter)) return (book: book, chapter: chapter);
    final daily = dailyVerse;
    return (book: daily.book, chapter: daily.chapter);
  }

  Future<void> setReadingPlace(String book, int chapter) =>
      _prefs.setString('reading', '$book-$chapter');

  Future<void> start() async {
    await setBible(bible);
  }

  Future<void> _set(String key, String value) async {
    await _prefs.setString(key, value);
    notifyListeners();
    await _publish();
  }

  Future<void> setColor(String id) => _set('theme', id);

  /// How many minutes each verse stays in the widgets.
  int get widgetInterval =>
      (_prefs.getInt('widget_interval') ?? usualInterval).clamp(1, wholeDay);

  Future<void> setWidgetInterval(int minutes) async {
    await _prefs.setInt('widget_interval', minutes);
    notifyListeners();
    await _publish();
  }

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

  Future<void> _publish() async {
    await Future.wait([widgets.publish(_snapshot()), _countFreeVerses()]);
  }

  WidgetSnapshot _snapshot() => WidgetSnapshot(
    bible: bible.id,
    bibleLabel: bible.abbreviation,
    theme: color,
    // The app shows its verse of the day from all topics.
    topic: allTopics,
    interval: widgetInterval,
    dailyOnly: !access.isOpen,
    openUntil: access.widgetOpenUntil,
    firstDay: _firstDay,
    freeCount: _opened,
    downloadedTexts: bible.isBuiltIn
        ? null
        : {for (final v in verses) v.id: textOf(v).text},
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
