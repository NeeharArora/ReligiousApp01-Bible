import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'modules.dart';

const _whole = 'Whole Bible', _picked = 'Picked verses';

/// Shows where the verses come from, and leads to the choice.
class VersesTile extends StatelessWidget {
  const VersesTile({super.key});

  @override
  Widget build(BuildContext context) => LinkTile(
    icon: Icons.library_books_outlined,
    label: 'Verses',
    detail: AppScope.of(context).usesWholeBible ? _whole : _picked,
    onTap: () => openScreen(context, const VersesScreen()),
  );
}

/// Chooses between the whole Bible and the picked verses.
class VersesScreen extends StatelessWidget {
  const VersesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    Widget row(String label, String detail, bool whole) {
      final isChosen = state.usesWholeBible == whole;
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(
          isChosen ? Icons.check_circle_rounded : Icons.circle_outlined,
          color: isChosen ? colors.primary : colors.outline,
        ),
        title: Text(label),
        subtitle: Text(detail),
        selected: isChosen,
        onTap: () => state.setUsesWholeBible(whole),
      );
    }

    return AppPage(
      title: 'Verses',
      intro: 'Which verses your widgets, wallpapers and “For you” choose from.',
      children: [
        Tile(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            children: [
              row(
                _whole,
                'Every verse. Widgets take the ones that make sense alone.',
                true,
              ),
              row(
                _picked,
                'The ${state.verses.length} verses we chose, sorted by topic.',
                false,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Verses with violence or hateful words are left off the cards and '
            'the widgets. Every chapter is complete under Bible in the menu.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
