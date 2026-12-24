import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/books.dart';
import 'bible_screen.dart';
import 'modules.dart';
import 'verse_screen.dart';

/// Every verse the person has saved, from the feed and from the Bibles.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final saved = state.saved;
    return AppPage(
      title: 'Saved',
      intro: saved.isEmpty
          ? 'Nothing saved yet. Tap the bookmark on a verse, or tap any '
                'verse in the Bible, to keep it here.'
          : null,
      children: [
        for (final place in saved)
          Tile(
            key: ValueKey(place.id),
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 18),
            onTap: () => openPlace(context, state, place),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(place.reference, style: text.titleLarge),
                    ),
                    IconButton(
                      tooltip: 'Remove from saved',
                      icon: const Icon(Icons.bookmark_rounded),
                      onPressed: () {
                        state.toggleSaved(place.id);
                        say(
                          context,
                          '${place.reference} removed',
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () => state.toggleSaved(place.id),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(state.textAt(place).text, style: text.bodyLarge),
                ),
                const SizedBox(height: 8),
                Text(state.textAt(place).source.name, style: text.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }
}

/// Opens a saved verse with its explanation, or in its chapter when it has
/// none.
void openPlace(BuildContext context, AppState state, VersePlace place) {
  final verse = state.cardAt(place);
  if (verse != null && state.canOpen(verse)) {
    return openScreen(context, VerseScreen(verse: verse));
  }
  final at = state.placeInBible(place);
  openScreen(
    context,
    BibleScreen(book: at.book, chapter: at.chapter, verse: at.verse),
  );
}
