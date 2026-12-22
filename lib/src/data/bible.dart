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
        '66366d082c956ee775abc4e421b29545d92b997750d97ee6e837dbbf6703fd11',
    downloadBytes: 4214087,
  ),
];

BibleInfo bibleInfo(String id) => bibleCatalog.firstWhere((b) => b.id == id);

class Bible {
  Bible._(this._books, this._titles, this._notes);

  factory Bible.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Bible._(
      json['books'] as Map<String, dynamic>,
      json['titles'] as Map<String, dynamic>? ?? const {},
      json['notes'] as Map<String, dynamic>? ?? const {},
    );
  }

  final Map<String, dynamic> _books;
  final Map<String, dynamic> _titles;
  final Map<String, dynamic> _notes;

  int chapterCount(String book) => (_books[book] as List?)?.length ?? 0;

  /// The verses of a chapter in order. A verse this Bible leaves out is empty.
  List<String> chapter(String book, int number) =>
      ((_books[book] as List)[number - 1] as List).cast<String>();

  /// The old heading above a psalm, such as "A Psalm by David."
  String? psalmTitle(int number) => _titles['$number'] as String?;

  /// Why a verse is empty in this Bible.
  String? note(String book, int chapter, int verse) =>
      _notes['$book $chapter:$verse'] as String?;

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
