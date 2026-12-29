import 'dart:convert';

import 'package:flutter/services.dart';

import 'books.dart';

/// Topics a person can filter verses and widgets by. The ids match the topics
/// in `assets/verses.json` and the widget's `verses.json`.
const topics = <String, String>{
  'peace': 'Peace',
  'hope': 'Hope',
  'strength': 'Strength',
  'love': 'Love',
  'faith': 'Faith',
  'comfort': 'Comfort',
  'wisdom': 'Wisdom',
  'forgiveness': 'Forgiveness',
  'praise': 'Praise',
  'guidance': 'Guidance',
};

class StudyNote {
  const StudyNote(this.title, this.text);
  final String title;
  final String text;
}

class Verse {
  const Verse({
    required this.id,
    required this.book,
    required this.chapter,
    required this.number,
    required this.reference,
    required this.topic,
    required this.note,
    this.study,
    this.passage,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    final study = json['study'] as Map<String, dynamic>?;
    return Verse(
      id: json['id'] as String,
      book: json['book'] as String,
      chapter: json['chapter'] as int,
      number: json['verse'] as int,
      reference: json['ref'] as String,
      topic: json['topic'] as String,
      note: json['note'] as String,
      study: study == null
          ? null
          : StudyNote(study['title'] as String, study['text'] as String),
    );
  }

  final String id;
  final String book;
  final int chapter;
  final int number;
  final String reference;

  /// Empty for a verse that is not one of the 300 picked ones.
  final String topic;

  /// Our own plain-English note, based on Matthew Henry's Concise Commentary.
  final String note;

  /// The Tyndale-based study note, shown unedited. Not every verse has one.
  final StudyNote? study;

  /// The first and last verse that [note] is about, when it explains a whole
  /// passage and not this verse alone.
  final (int, int)? passage;

  /// Such as "Peace", or the kind of book for a verse without a topic.
  String get label => topics[topic] ?? bookKind(book);
}

Future<List<Verse>> loadVerses(AssetBundle bundle) async {
  final raw = jsonDecode(await bundle.loadString('assets/verses.json')) as List;
  return [for (final v in raw) Verse.fromJson(v as Map<String, dynamic>)];
}

/// Every verse that has a card, in the order of the Bible. Verses with violence
/// or hateful wording have none; they are in content/left_out.txt.
class WholeBible {
  WholeBible._(this.verses, this._step, this._daily) {
    for (final (i, v) in verses.indexed) {
      _index[v.id] = i;
      (_books[v.book] ??= []).add(v);
    }
  }

  final List<Verse> verses;
  final int _step;
  final List<String> _daily;
  final _index = <String, int>{};
  final _books = <String, List<Verse>>{};

  Verse? operator [](String id) => switch (_index[id]) {
    final i? => verses[i],
    null => null,
  };

  List<Verse> book(String id) => _books[id]!;

  /// "For you" jumps through the Bible, so that neighbors come from different
  /// books, and shows every verse once before any comes again.
  late final List<Verse> mixed = [
    for (var i = 0; i < verses.length; i++) verses[i * _step % verses.length],
  ];
  late final _places = {for (final (i, v) in mixed.indexed) v.id: i};

  /// Where a verse stands in [mixed]. The widget has the same numbers.
  int placeOf(Verse v) => _places[v.id]!;

  /// The verse for a day: one that makes sense by itself.
  Verse daily(DateTime now) => this[_daily[dayNumber(now) % _daily.length]]!;
}

/// Reads `assets/cards.json`, made by tool/whole_bible.py. The [picked] verses
/// keep their own notes.
Future<WholeBible> loadWholeBible(
  AssetBundle bundle,
  List<Verse> picked,
) async {
  final raw = jsonDecode(
    await bundle.loadString('assets/cards.json', cache: false),
  ) as Map<String, dynamic>;
  final own = {for (final v in picked) v.id: v};
  final books = raw['books'] as Map<String, dynamic>;
  final verses = <Verse>[];
  for (final MapEntry(key: book, value: data) in books.entries) {
    final counts = (data['verses'] as List).cast<int>();
    final off = {for (final [c, v] in data['off'] as List) (c, v)};
    final passages = <int, List<List<dynamic>>>{};
    for (final p in data['notes'] as List) {
      (passages[p[0] as int] ??= []).add(p as List);
    }
    for (final (i, count) in counts.indexed) {
      final chapter = i + 1;
      final name = chapterName(book, chapter);
      for (var number = 1; number <= count; number++) {
        if (off.contains((chapter, number))) continue;
        final id = '$book-$chapter-$number';
        if (own[id] case final verse?) {
          verses.add(verse);
          continue;
        }
        final [_, int first, int last, String note] = passages[chapter]!
            .firstWhere((p) => number >= p[1] && number <= p[2]);
        verses.add(
          Verse(
            id: id,
            book: book,
            chapter: chapter,
            number: number,
            reference: '$name:$number',
            topic: '',
            note: note,
            passage: (first, last),
          ),
        );
      }
    }
  }
  return WholeBible._(
    verses,
    raw['step'] as int,
    (raw['daily'] as List).cast<String>(),
  );
}

const studyNoteCredit =
    'Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale '
    'Open Study Notes © 2023 Tyndale House Publishers. License: CC BY-SA 4.0.';

/// Position of the daily verse in a list of [length] verses.
///
/// `VerseWidget.swift` uses the same rule, so the widget and the app always
/// show the same verse on the same day. Change both together.
int dailyIndex(DateTime now, int length) => (dayNumber(now) * 37) % length;

/// Days since 1970 on the person's own calendar.
int dayNumber(DateTime now) => DateTime.utc(
  now.year,
  now.month,
  now.day,
).difference(DateTime.utc(1970)).inDays;

final _direction = RegExp(
  r'\s*For the (?:music director|choirmaster|Chief Musician)\b[^“”]*$',
  caseSensitive: false,
);
final _unfinished = RegExp(r'(?:\s*[,;:—–-]\s*|(?<=\w))([”’]*)$');

/// How a verse reads by itself, outside its chapter. A verse can start or stop in the
/// middle of a sentence or a quotation, so this adds "…" and the missing
/// quotation marks. A note to the musicians at the end is left out. No other
/// word changes, and the Bible reader always shows the verse as printed.
///
/// The same rules as tool/card_text.py, which prepares the widget's verses.
String cardText(String verse) {
  var text = verse
      .replaceFirst(_direction, '')
      .replaceFirstMapped(_unfinished, (m) => '…${m[1]}');
  if (text.startsWith(RegExp('[“‘]*[a-z]'))) {
    text = text.replaceFirstMapped(RegExp('^[“‘]*'), (m) => '${m[0]}…');
  }
  var open = 0, missing = 0;
  for (final mark in text.split('')) {
    if (mark == '“') open++;
    if (mark == '”') open > 0 ? open-- : missing++;
  }
  text = '${'“' * missing}$text${'”' * open}';
  // A quotation inside a quotation.
  final closed = text.contains(RegExp('[.!?,…]’'));
  if (closed && !text.contains('‘')) {
    text = text.replaceFirstMapped(RegExp('^“*'), (m) => '${m[0]}‘');
  } else if (!closed && text.contains('‘')) {
    text = text.replaceFirstMapped(RegExp(r'”*$'), (m) => '’${m[0]}');
  }
  return text;
}
