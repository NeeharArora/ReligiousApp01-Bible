import 'dart:convert';

import 'package:flutter/services.dart';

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
    required this.freeRank,
    this.study,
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
      freeRank: json['free'] as int,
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
  final String topic;

  /// Our own plain-English note, based on Matthew Henry's Concise Commentary.
  final String note;

  /// The place in the order in which verses open for free: the first ten at
  /// once, then one more every day. The widget's `verses.json` has the same.
  final int freeRank;

  /// The Tyndale-based study note, shown unedited. Not every verse has one.
  final StudyNote? study;
}

Future<List<Verse>> loadVerses(AssetBundle bundle) async {
  final raw = jsonDecode(await bundle.loadString('assets/verses.json')) as List;
  return [for (final v in raw) Verse.fromJson(v as Map<String, dynamic>)];
}

const studyNoteCredit =
    'Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale '
    'Open Study Notes © 2023 Tyndale House Publishers. License: CC BY-SA 4.0.';

/// How many verses are free from the start.
const freeAtStart = 10;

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
