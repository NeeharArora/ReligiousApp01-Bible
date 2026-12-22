import 'dart:convert';

/// A Bible the app knows about, whether or not its text is on the phone yet.
class BibleInfo {
  const BibleInfo({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.description,
    this.downloadSha256,
    this.downloadBytes,
  });

  final String id;
  final String name;
  final String abbreviation;
  final String description;

  /// Set only for Bibles that are downloaded. The file must match this hash.
  final String? downloadSha256;
  final int? downloadBytes;

  bool get isBuiltIn => downloadSha256 == null;
}

const defaultBibleId = 'web';

const bibleCatalog = <BibleInfo>[
  BibleInfo(
    id: 'web',
    name: 'World English Bible',
    abbreviation: 'WEB',
    description: 'Clear, modern English',
  ),
  BibleInfo(
    id: 'bsb',
    name: 'Berean Standard Bible',
    abbreviation: 'BSB',
    description: 'Smooth, modern English',
  ),
  BibleInfo(
    id: 'kjv',
    name: 'King James Version',
    abbreviation: 'KJV',
    description: 'Traditional English',
    downloadSha256:
        '141066f6e0d3910e51d20bf231a8081f99357021e037cab410ddd5fe2f958cd3',
    downloadBytes: 4207826,
  ),
];

BibleInfo bibleInfo(String id) => bibleCatalog.firstWhere((b) => b.id == id);

class Bible {
  Bible._(this._books);

  factory Bible.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Bible._(json['books'] as Map<String, dynamic>);
  }

  final Map<String, dynamic> _books;

  /// The verse text, or null when this Bible leaves the verse out.
  String? text(String book, int chapter, int verse) {
    final chapters = _books[book] as List?;
    if (chapters == null || chapter > chapters.length) return null;
    final verses = chapters[chapter - 1] as List;
    if (verse > verses.length) return null;
    final text = verses[verse - 1] as String;
    return text.isEmpty ? null : text;
  }
}
