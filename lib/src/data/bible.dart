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

/// One line of a verse as the publisher prints it.
typedef PrintedLine = ({String text, int indent, bool gapBefore});

class Bible {
  Bible._(this._books, this._titles, this._notes, this._layout);

  factory Bible.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Bible._(
      json['books'] as Map<String, dynamic>,
      json['titles'] as Map<String, dynamic>? ?? const {},
      json['notes'] as Map<String, dynamic>? ?? const {},
      json['layout'] as Map<String, dynamic>? ?? const {},
    );
  }

  final Map<String, dynamic> _books;
  final Map<String, dynamic> _titles;
  final Map<String, dynamic> _notes;
  final Map<String, dynamic> _layout;

  int chapterCount(String book) => (_books[book] as List?)?.length ?? 0;

  /// The verses of a chapter in order. A verse this Bible leaves out is empty.
  List<String> chapter(String book, int number) =>
      ((_books[book] as List)[number - 1] as List).cast<String>();

  /// The old heading above a psalm, such as "A Psalm by David."
  String? psalmTitle(int number) => _titles['$number'] as String?;

  /// Why a verse is empty in this Bible.
  String? note(String book, int chapter, int verse) =>
      _notes['$book $chapter:$verse'] as String?;

  /// The lines of a verse. Prose is one line with indent 0; poetry has indents
  /// 1 and 2, and 3 for words set at the right edge, such as "Selah". The first line's gap also marks a new paragraph or stanza.
  List<PrintedLine> lines(String book, int chapter, int verse) {
    final words = text(book, chapter, verse) ?? '';
    final marks = (_layout['$book $chapter:$verse'] as List?)?.cast<int>();
    final gap = marks != null && marks[0] == 1;
    if (marks == null || marks.length == 1) {
      return [(text: words, indent: 0, gapBefore: gap)];
    }
    return [
      for (var i = 1; i < marks.length; i += 3)
        (
          text: words
              .substring(
                marks[i],
                i + 3 < marks.length ? marks[i + 3] : words.length,
              )
              .trimRight(),
          indent: marks[i + 1],
          gapBefore: i == 1 ? gap : marks[i + 2] == 1,
        ),
    ];
  }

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
