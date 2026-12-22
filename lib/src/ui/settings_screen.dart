import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import 'bible_list.dart';
import 'card_theme.dart';
import 'modules.dart';
import 'unlock_screen.dart';
import 'verse_card.dart';
import 'widget_guide_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final access = state.access;
    void chooseColor(String id) => access.isOpen
        ? state.setColor(id)
        : openScreen(context, const UnlockScreen());
    return AppPage(
      title: 'Settings',
      children: [
        const Tile(
          title: 'Bible',
          padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: BibleList(),
        ),
        Tile(
          title: 'Card colors',
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
          child: PalettePicker(chosen: state.color, onChosen: chooseColor),
        ),
        Tile(
          title: 'Or one color',
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ColorPicker(chosen: state.color, onChosen: chooseColor),
              for (final t in verseCardThemes)
                if (t.id == state.color)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                    child: Text(
                      '${t.name}, for ${t.meaning}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
            ],
          ),
        ),
        LinkTile(
          icon: Icons.widgets_rounded,
          label: 'Add the verse widget',
          detail: 'Step by step, with pictures',
          onTap: () => openScreen(context, const WidgetGuideScreen()),
        ),
        LinkTile(
          icon: Icons.lock_open_rounded,
          label: switch (access.level) {
            AccessLevel.notStarted => 'One verse a day',
            AccessLevel.trial =>
              'Trial: ${access.trialDaysLeft} '
                  '${access.trialDaysLeft == 1 ? 'day' : 'days'} left',
            AccessLevel.ended => 'Trial ended: one verse a day',
            AccessLevel.unlocked => 'Everything unlocked',
          },
          detail: 'Trial, payment and restore',
          onTap: () => openScreen(context, const UnlockScreen()),
        ),
        LinkTile(
          icon: Icons.info_rounded,
          label: 'Sources and licenses',
          onTap: () => openScreen(context, const SourcesScreen()),
        ),
      ],
    );
  }
}

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget part(String title, String body) => Tile(
      title: title,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SelectableText(body, style: text.bodyLarge),
    );
    return AppPage(
      title: 'Sources',
      children: [
        part(
          'Bibles',
          'The World English Bible and the Berean Standard Bible are in the '
              'public domain. The King James Version is in the public domain '
              'outside the United Kingdom. All texts come from eBible.org.',
        ),
        part(
          'Explanations',
          "The first note on each card is our own, based on Matthew Henry's "
              'Concise Commentary on the Whole Bible, which is in the public '
              'domain.',
        ),
        part(
          'Study notes',
          '$studyNoteCredit The wording is unchanged; formatting and links '
              'have been removed.\n\n'
              'https://creativecommons.org/licenses/by-sa/4.0/\n'
              'https://github.com/BibleAquifer/AquiferOpenStudyNotes',
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showLicensePage(context: context),
            child: const Text('Software licenses'),
          ),
        ),
      ],
    );
  }
}
