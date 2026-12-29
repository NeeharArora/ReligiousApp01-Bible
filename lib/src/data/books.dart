/// The 66 books in order. The first 39 are the Old Testament.
const bookNames = <String, String>{
  'GEN': 'Genesis',
  'EXO': 'Exodus',
  'LEV': 'Leviticus',
  'NUM': 'Numbers',
  'DEU': 'Deuteronomy',
  'JOS': 'Joshua',
  'JDG': 'Judges',
  'RUT': 'Ruth',
  '1SA': '1 Samuel',
  '2SA': '2 Samuel',
  '1KI': '1 Kings',
  '2KI': '2 Kings',
  '1CH': '1 Chronicles',
  '2CH': '2 Chronicles',
  'EZR': 'Ezra',
  'NEH': 'Nehemiah',
  'EST': 'Esther',
  'JOB': 'Job',
  'PSA': 'Psalms',
  'PRO': 'Proverbs',
  'ECC': 'Ecclesiastes',
  'SNG': 'Song of Solomon',
  'ISA': 'Isaiah',
  'JER': 'Jeremiah',
  'LAM': 'Lamentations',
  'EZK': 'Ezekiel',
  'DAN': 'Daniel',
  'HOS': 'Hosea',
  'JOL': 'Joel',
  'AMO': 'Amos',
  'OBA': 'Obadiah',
  'JON': 'Jonah',
  'MIC': 'Micah',
  'NAM': 'Nahum',
  'HAB': 'Habakkuk',
  'ZEP': 'Zephaniah',
  'HAG': 'Haggai',
  'ZEC': 'Zechariah',
  'MAL': 'Malachi',
  'MAT': 'Matthew',
  'MRK': 'Mark',
  'LUK': 'Luke',
  'JHN': 'John',
  'ACT': 'Acts',
  'ROM': 'Romans',
  '1CO': '1 Corinthians',
  '2CO': '2 Corinthians',
  'GAL': 'Galatians',
  'EPH': 'Ephesians',
  'PHP': 'Philippians',
  'COL': 'Colossians',
  '1TH': '1 Thessalonians',
  '2TH': '2 Thessalonians',
  '1TI': '1 Timothy',
  '2TI': '2 Timothy',
  'TIT': 'Titus',
  'PHM': 'Philemon',
  'HEB': 'Hebrews',
  'JAS': 'James',
  '1PE': '1 Peter',
  '2PE': '2 Peter',
  '1JN': '1 John',
  '2JN': '2 John',
  '3JN': '3 John',
  'JUD': 'Jude',
  'REV': 'Revelation',
};

const oldTestamentLength = 39;

/// One verse anywhere in the Bible.
class VersePlace {
  const VersePlace(this.book, this.chapter, this.verse);

  /// Reads an id such as `JHN-3-16`, the same form the cards use.
  static VersePlace? tryParse(String id) {
    final parts = id.split('-');
    if (parts.length != 3 || !bookNames.containsKey(parts[0])) return null;
    final chapter = int.tryParse(parts[1]);
    final verse = int.tryParse(parts[2]);
    if (chapter == null || verse == null) return null;
    return VersePlace(parts[0], chapter, verse);
  }

  final String book;
  final int chapter;
  final int verse;

  /// Bibles print the closing praise of Romans in one of two places.
  VersePlace? get elsewhere => switch ((book, chapter, verse)) {
    ('ROM', 14, >= 24 && <= 26) => VersePlace(book, 16, verse + 1),
    ('ROM', 16, >= 25 && <= 27) => VersePlace(book, 14, verse - 1),
    _ => null,
  };

  String get id => '$book-$chapter-$verse';
  ({String book, int chapter, int verse}) get parts =>
      (book: book, chapter: chapter, verse: verse);
  String get reference => '${chapterName(book, chapter)}:$verse';
}

/// The kind of book, named on cards that belong to no topic.
String bookKind(String book) {
  final at = bookNames.keys.toList().indexOf(book);
  return switch (at) {
    < 5 => 'Law',
    < 17 => 'History',
    17 || 19 || 20 => 'Wisdom',
    18 => 'Psalm',
    21 => 'Song',
    < oldTestamentLength => 'Prophets',
    < 43 => 'Gospel',
    43 => 'History',
    65 => 'Prophecy',
    _ => 'Letter',
  };
}

/// "John 3", or "Psalm 23" for a single psalm.
String chapterName(String book, int chapter) =>
    '${book == 'PSA' ? 'Psalm' : bookNames[book]} $chapter';
