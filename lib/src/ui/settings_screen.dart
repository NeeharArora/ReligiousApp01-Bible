import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import 'bible_list.dart';
import 'card_theme.dart';
import 'unlock_screen.dart';
import 'verse_card.dart';
import 'widget_guide_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final open = state.access.isOpen;
    final text = Theme.of(context).textTheme;
    void push(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
        children: [
          Text('Bible', style: text.titleLarge),
          const SizedBox(height: 4),
          const BibleList(),
          const SizedBox(height: 28),
          Text('Card color', style: text.titleLarge),
          const SizedBox(height: 14),
          _ThemePicker(
            chosen: state.theme,
            onChosen: open ? state.setTheme : (_) => push(const UnlockScreen()),
          ),
          const SizedBox(height: 28),
          Text('Home Screen', style: text.titleLarge),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.widgets_outlined),
            title: const Text('Add the verse widget'),
            subtitle: const Text('Step by step, with pictures'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(const WidgetGuideScreen()),
          ),
          const SizedBox(height: 20),
          Text('Your access', style: text.titleLarge),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.lock_open_outlined),
            title: Text(switch (state.access.level) {
              AccessLevel.notStarted => 'One verse a day',
              AccessLevel.trial =>
                'Trial: ${state.access.trialDaysLeft} '
                    '${state.access.trialDaysLeft == 1 ? 'day' : 'days'} left',
              AccessLevel.ended => 'Trial ended: one verse a day',
              AccessLevel.unlocked => 'Everything unlocked',
            }),
            subtitle: const Text('Trial, payment and restore'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(const UnlockScreen()),
          ),
          const SizedBox(height: 20),
          Text('About', style: text.titleLarge),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.info_outline),
            title: const Text('Sources and licenses'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(const SourcesScreen()),
          ),
        ],
      ),
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.chosen, required this.onChosen});
  final VerseCardTheme chosen;
  final ValueChanged<VerseCardTheme> onChosen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          for (final t in verseCardThemes)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Semantics(
                button: true,
                selected: t.id == chosen.id,
                label: t.name,
                child: GestureDetector(
                  onTap: () => onChosen(t),
                  child: Container(
                    width: 48,
                    height: 62,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        width: 2,
                        color: t.id == chosen.id
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0x00000000),
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: t.gradient,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: const Color(0x33000000)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(chosen.name, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );
}

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget part(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleLarge),
          const SizedBox(height: 6),
          SelectableText(body, style: text.bodyLarge),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Sources')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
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
          part('Font', 'EB Garamond, under the SIL Open Font License 1.1.'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showLicensePage(context: context),
              child: const Text('Software licenses'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Adds the font's license to the software license page.
void registerFontLicense() => LicenseRegistry.addLicense(() async* {
  yield LicenseEntryWithLineBreaks([
    'EB Garamond',
  ], await rootBundle.loadString('assets/fonts/OFL.txt'));
});
