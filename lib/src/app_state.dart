import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/bible.dart';
import 'data/books.dart';
import 'data/content.dart';
import 'services/bible_store.dart';
import 'services/coffee.dart';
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
    required this.whole,
    required this.bibles,
    required this.coffee,
    required this.widgets,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    coffee.addListener(notifyListeners);
  }

  final SharedPreferences _prefs;

  /// The 300 picked verses, sorted by topic.
  final List<Verse> verses;
  final WholeBible whole;
  final BibleStore bibles;
  final Coffee coffee;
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
    final position = topic == allTopics && usesWholeBible
        ? whole.placeOf(v)
        : max(0, _inTopic(topic).indexOf(v));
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

  /// Whether "For you", the widgets and today's verse use the whole Bible or
  /// only the picked verses.
  bool get usesWholeBible => _prefs.getString('verses') != 'picked';

  Future<void> setUsesWholeBible(bool whole) =>
      _set('verses', whole ? 'whole' : 'picked');

  /// Today's verse. `VerseWidget.swift` has the same rule. Change both together.
  Verse get dailyVerse => usesWholeBible
      ? whole.daily(_clock())
      : verses[dailyIndex(_clock(), verses.length)];

  /// [topic] can also be a book, such as `JHN`.
  List<Verse> _inTopic(String topic) => topic == allTopics
      ? verses
      : bookNames.containsKey(topic)
      ? whole.book(topic)
      : verses.where((v) => v.topic == topic).toList();

  /// The verses to swipe through in a topic, or in all of them: today's verse
  /// first, then the rest. The whole Bible goes on where the person stopped, so
  /// no verse comes twice before all of them were shown.
  List<Verse> feed(String topic) {
    if (topic == allTopics && usesWholeBible) {
      final today = dailyVerse, mixed = whole.mixed;
      final next = _next % mixed.length;
      final rest = [
        for (final v in mixed.skip(next))
          if (v != today) v,
        for (final v in mixed.take(next))
          if (v != today) v,
      ];
      // Two neighbors never have the same color. Palettes have 5 or 10.
      if ((whole.placeOf(today) - whole.placeOf(rest.first)) % 5 == 0) {
        rest.insert(1, rest.removeAt(0));
      }
      return [today, ...rest];
    }
    final pool = _inTopic(topic);
    final start = max(0, pool.indexOf(dailyVerse));
    return [...pool.skip(start), ...pool.take(start)];
  }

  /// The first place in [WholeBible.mixed] that was not shown yet.
  int get _next => _prefs.getInt('whole_next') ?? 0;

  /// Remembers that "For you" has come as far as [v].
  Future<void> passed(Verse v) =>
      _prefs.setInt('whole_next', whole.placeOf(v) + 1);

  /// Where each book was left under "Books", the latest one last.
  List<Verse> get bookPlaces => [
    for (final id in _prefs.getStringList('book_places') ?? const <String>[])
      ?whole[id],
  ];

  Future<void> setBookPlace(Verse v) => _prefs.setStringList('book_places', [
    for (final other in bookPlaces)
      if (other.book != v.book) other.id,
    v.id,
  ]);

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

  int chapterCount(String book) => openBible.chapterCount(book);

  /// The chosen Bible, to read from beginning to end.
  Bible get openBible => _bible!;

  /// The card for a place in the Bible, when there is one.
  Verse? cardAt(VersePlace p) => whole[p.id] ?? whole[p.elsewhere?.id ?? ''];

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

  Future<void> start() async {
    for (final key in _outdated) {
      await _prefs.remove(key);
    }
    await setBible(bible);
  }

  /// What earlier versions kept to count free verses and paid days.
  static const _outdated = [
    'first_day', 'free_count', 'unlocked', 'trial_started_at', //
    'premium_until', 'premium_trial', 'premium_renews', 'premium_over',
    'premium_needs_payment', 'premium_grace_until', 'premium_since',
  ];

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

  Future<void> _publish() => widgets.publish(_snapshot());

  WidgetSnapshot _snapshot() => WidgetSnapshot(
    bible: bible.id,
    bibleLabel: bible.abbreviation,
    theme: color,
    // The app shows its verse of the day from all topics.
    topic: allTopics,
    interval: widgetInterval,
    usesWholeBible: usesWholeBible,
    downloadedTexts: bible.isBuiltIn
        ? null
        : {for (final v in verses) v.id: textOf(v).text},
  );

  @override
  void dispose() {
    coffee.removeListener(notifyListeners);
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
