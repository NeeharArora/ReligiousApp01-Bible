import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'bible_screen.dart';
import 'modules.dart';

/// Every verse the person has saved, from the cards and from the Bibles.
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
          ? 'Nothing saved yet. Tap the bookmark on a card, or tap any verse '
                'in the Bible, to keep it here.'
          : null,
      children: [
        for (final place in saved)
          Tile(
            key: ValueKey(place.id),
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 18),
            onTap: () {
              final (:book, :chapter, :verse) = state.placeInBible(place).parts;
              openScreen(
                context,
                BibleScreen(book: book, chapter: chapter, verse: verse),
              );
            },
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
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(
                            SnackBar(
                              content: Text('${place.reference} removed'),
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: () => state.toggleSaved(place.id),
                              ),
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
