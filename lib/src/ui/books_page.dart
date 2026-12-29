import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/books.dart';
import '../data/content.dart';
import 'feed_screen.dart';
import 'modules.dart';
import 'swipe_arrow.dart';

/// All 66 books. Each one opens as cards to swipe through in order.
class BooksPage extends StatefulWidget {
  const BooksPage({super.key, required this.lessons});
  final SwipeLessons lessons;

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage>
    with AutomaticKeepAliveClientMixin {
  /// Keeps the place in the list while the person looks at another tab.
  @override
  bool get wantKeepAlive => true;

  Future<void> _open(Verse verse) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookScreen(start: verse, lessons: widget.lessons),
      ),
    );
    // "Go on reading" now names another verse.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final columns = MediaQuery.textScalerOf(context).scale(1) > 1.6 ? 1 : 2;
    final left = {for (final v in state.bookPlaces) v.book: v};
    final names = bookNames.entries.toList();

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
      child: Semantics(
        header: true,
        child: Text(label, style: text.titleMedium?.copyWith(fontSize: 18)),
      ),
    );

    Widget book(MapEntry<String, String> entry) {
      final verses = state.whole.book(entry.key);
      final chapters = state.chapterCount(entry.key);
      return Semantics(
        button: true,
        child: Tile(
          key: ValueKey('book-${entry.key}'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => _open(left[entry.key] ?? verses.first),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.value,
                style: text.titleMedium?.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 2),
              Text(
                chapters == 1 ? '1 chapter' : '$chapters chapters',
                style: text.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    Widget grid(List<MapEntry<String, String>> books) => SliverList.builder(
      itemCount: (books.length / columns).ceil(),
      itemBuilder: (context, row) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: IntrinsicHeight(
          child: Row(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = row * columns; i < (row + 1) * columns; i++)
                Expanded(
                  child: i < books.length ? book(books[i]) : const SizedBox(),
                ),
            ],
          ),
        ),
      ),
    );

    return CustomScrollView(
      primary: false,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            18,
            22,
            18,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Books',
                        style: text.headlineMedium?.copyWith(fontSize: 32),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 16),
                    child: Text(
                      'Choose one and swipe through it, verse by verse.',
                      style: text.bodyLarge?.copyWith(
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (state.bookPlaces.lastOrNull case final last?)
                    LinkTile(
                      icon: Icons.menu_book_rounded,
                      label: 'Go on reading',
                      detail: last.reference,
                      onTap: () => _open(last),
                    ),
                  heading('Old Testament'),
                ],
              ),
              grid(names.sublist(0, oldTestamentLength)),
              SliverToBoxAdapter(child: heading('New Testament')),
              grid(names.sublist(oldTestamentLength)),
            ],
          ),
        ),
      ],
    );
  }
}

/// One book as cards, in the order of the Bible.
class BookScreen extends StatefulWidget {
  const BookScreen({super.key, required this.start, required this.lessons});

  /// The verse to begin with.
  final Verse start;
  final SwipeLessons lessons;

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late final _state = context
      .getInheritedWidgetOfExactType<AppScope>()!
      .notifier!;
  late final _book = widget.start.book;
  late final _verses = _state.whole.book(_book);
  late final _places = {_book: max(0, _verses.indexOf(widget.start))};
  late int _chapter = widget.start.chapter;
  int _round = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_state.setBookPlace(widget.start));
  }

  void _shown(int page, Verse verse) {
    unawaited(_state.setBookPlace(verse));
    if (verse.chapter != _chapter) setState(() => _chapter = verse.chapter);
  }

  Future<void> _pickChapter() async {
    // A chapter whose verses were all left off the cards is not offered.
    final chapters = {for (final v in _verses) v.chapter}.toList();
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                bookNames[_book]!,
                textAlign: TextAlign.center,
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in chapters)
                    Semantics(
                      label: chapterName(_book, c),
                      selected: c == _chapter,
                      excludeSemantics: true,
                      button: true,
                      onTap: () => Navigator.pop(sheet, c),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(52, 48),
                          backgroundColor: c == _chapter
                              ? Theme.of(sheet).colorScheme.primary
                              : Theme.of(sheet).colorScheme.surfaceContainerLow,
                          foregroundColor: c == _chapter
                              ? Theme.of(sheet).colorScheme.onPrimary
                              : Theme.of(sheet).colorScheme.onSurface,
                        ),
                        onPressed: () => Navigator.pop(sheet, c),
                        child: Text('$c'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    final page = _verses.indexWhere((v) => v.chapter == chosen);
    setState(() {
      _places[_book] = page;
      _chapter = chosen;
      _round++;
    });
    unawaited(_state.setBookPlace(_verses[page]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 46,
      backgroundColor: barColor,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      centerTitle: true,
      title: Semantics(
        button: true,
        hint: 'Choose a chapter',
        child: InkWell(
          onTap: _pickChapter,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      chapterName(_book, _chapter),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, size: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    body: VerseFeed(
      key: ValueKey(_round),
      topic: _book,
      verses: _verses,
      places: _places,
      lessons: widget.lessons,
      hasEnd: true,
      onShown: _shown,
    ),
  );
}
