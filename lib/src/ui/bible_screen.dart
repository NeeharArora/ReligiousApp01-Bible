import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/bible.dart';
import '../data/books.dart';
import '../data/content.dart';
import 'modules.dart';
import 'verse_card.dart';

/// Reads the chosen Bible, one chapter at a time.
class BibleScreen extends StatefulWidget {
  const BibleScreen({
    super.key,
    required this.book,
    required this.chapter,
    this.verse,
  });

  final String book;
  final int chapter;

  /// The verse to scroll to when the chapter opens.
  final int? verse;

  @override
  State<BibleScreen> createState() => _BibleScreenState();
}

class _BibleScreenState extends State<BibleScreen> {
  final _scroll = ScrollController();
  final _target = GlobalKey();
  late String _book = widget.book;
  late int _chapter = widget.chapter;
  late int? _verse = widget.verse;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppScope.of(context).setReadingPlace(_book, _chapter);
      final target = _target.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: .2);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(String book, int chapter) {
    setState(() {
      _book = book;
      _chapter = chapter;
      _verse = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    AppScope.of(context).setReadingPlace(book, chapter);
  }

  /// The chapter before or after this one, across books.
  ({String book, int chapter})? _step(Bible bible, int by) {
    final next = _chapter + by;
    if (next >= 1 && next <= bible.chapterCount(_book)) {
      return (book: _book, chapter: next);
    }
    final books = bookNames.keys.toList();
    final at = books.indexOf(_book) + by;
    if (at < 0 || at >= books.length) return null;
    return (
      book: books[at],
      chapter: by > 0 ? 1 : bible.chapterCount(books[at]),
    );
  }

  Future<void> _choose() async {
    final picked = await Navigator.of(context).push(
      MaterialPageRoute<({String book, int chapter})>(
        builder: (_) => BookPicker(current: _book),
      ),
    );
    if (picked != null && mounted) _go(picked.book, picked.chapter);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final bible = state.openBible;
    final verses = bible.chapter(_book, _chapter);
    final title = _book == 'PSA' ? bible.psalmTitle(_chapter) : null;
    final before = _step(bible, -1);
    final after = _step(bible, 1);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        titleSpacing: 0,
        title: TextButton(
          onPressed: _choose,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  chapterName(_book, _chapter),
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge,
                ),
              ),
              const Icon(Icons.expand_more_rounded),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Pills(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
                options: {
                  for (final b in bibleCatalog)
                    if (state.bibles.isInstalled(b)) b.id: b.name,
                },
                chosen: state.bible.id,
                onChosen: (id) => state.setBible(bibleInfo(id)),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                        child: Text(title, style: text.bodyMedium),
                      ),
                    for (final (i, words) in verses.indexed)
                      _VerseLine(
                        key: i + 1 == _verse ? _target : null,
                        place: VersePlace(_book, _chapter, i + 1),
                        words: words,
                        note: bible.note(_book, _chapter, i + 1),
                        marked: i + 1 == _verse,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Step(place: before, forward: false, onGo: _go),
                  _Step(place: after, forward: true, onGo: _go),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.place, required this.forward, required this.onGo});
  final ({String book, int chapter})? place;
  final bool forward;
  final void Function(String book, int chapter) onGo;

  @override
  Widget build(BuildContext context) {
    final place = this.place;
    if (place == null) return const SizedBox(height: 48);
    return Flexible(
      child: TextButton.icon(
        onPressed: () => onGo(place.book, place.chapter),
        iconAlignment: forward ? IconAlignment.end : IconAlignment.start,
        icon: Icon(
          forward ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
        ),
        label: Text(
          chapterName(place.book, place.chapter),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _VerseLine extends StatelessWidget {
  const _VerseLine({
    super.key,
    required this.place,
    required this.words,
    required this.note,
    required this.marked,
  });

  final VersePlace place;
  final String words;
  final String? note;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final number = TextSpan(
      text: '${place.verse}  ',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: colors.onSurfaceVariant,
      ),
    );
    if (words.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text.rich(
          TextSpan(
            children: [
              number,
              TextSpan(text: note ?? 'This Bible leaves this verse out.'),
            ],
          ),
          style: text.bodyMedium,
        ),
      );
    }
    final saved = state.isSaved(place.id);
    return Semantics(
      button: true,
      child: Material(
        color: marked ? colors.surfaceContainerHighest : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _actions(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        number,
                        TextSpan(text: words),
                      ],
                    ),
                    style: text.bodyLarge?.copyWith(fontSize: 19, height: 1.5),
                  ),
                ),
                if (saved)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 5),
                    child: Icon(
                      Icons.bookmark_rounded,
                      size: 18,
                      color: colors.primary,
                      semanticLabel: 'Saved',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context) {
    final state = AppScope.of(context);
    final card = state.cardAt(place);
    final saved = state.isSaved(place.id);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) {
        ListTile action(IconData icon, String label, VoidCallback onTap) =>
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () {
                Navigator.of(sheet).pop();
                onTap();
              },
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  place.reference,
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                action(
                  saved
                      ? Icons.bookmark_remove_rounded
                      : Icons.bookmark_add_rounded,
                  saved ? 'Remove from saved' : 'Save verse',
                  () => state.toggleSaved(place.id),
                ),
                if (card != null)
                  action(
                    Icons.style_rounded,
                    'Open the card and explanation',
                    () => openScreen(context, CardScreen(verse: card)),
                  ),
                action(Icons.copy_rounded, 'Copy verse', () {
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          '$words\n${place.reference} '
                          '(${state.bible.name})',
                    ),
                  );
                }),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One verse card on a screen of its own.
class CardScreen extends StatelessWidget {
  const CardScreen({super.key, required this.verse});
  final Verse verse;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final shown = state.textOf(verse);
    final look = state.lookOf(verse);
    return Scaffold(
      appBar: AppBar(toolbarHeight: 48),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: VerseCard(
            verse: verse,
            text: shown.text,
            source: shown.source,
            theme: look.theme,
            motif: look.motif,
            isSaved: state.isSaved(verse.id),
            onSave: () => state.toggleSaved(verse.id),
          ),
        ),
      ),
    );
  }
}

/// Chooses a book, then a chapter in it.
class BookPicker extends StatefulWidget {
  const BookPicker({super.key, required this.current});
  final String current;

  @override
  State<BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends State<BookPicker> {
  late bool _old =
      bookNames.keys.toList().indexOf(widget.current) < oldTestamentLength;

  @override
  Widget build(BuildContext context) {
    final bible = AppScope.of(context).openBible;
    final books = _old
        ? bookNames.entries.take(oldTestamentLength)
        : bookNames.entries.skip(oldTestamentLength);
    return AppPage(
      title: 'Books',
      children: [
        Pills(
          options: const {true: 'Old Testament', false: 'New Testament'},
          chosen: _old,
          onChosen: (v) => setState(() => _old = v),
        ),
        Tile(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            // A new list for each testament, so an open book does not carry over.
            key: ValueKey(_old),
            children: [
              for (final MapEntry(key: id, value: name) in books)
                ExpansionTile(
                  key: ValueKey(id),
                  title: Text(name),
                  shape: const Border(),
                  initiallyExpanded: id == widget.current,
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var c = 1; c <= bible.chapterCount(id); c++)
                          Semantics(
                            label: chapterName(id, c),
                            excludeSemantics: true,
                            button: true,
                            onTap: () => _pick(id, c),
                            child: TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(52, 48),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () => _pick(id, c),
                              child: Text('$c'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _pick(String book, int chapter) =>
      Navigator.of(context).pop((book: book, chapter: chapter));
}
