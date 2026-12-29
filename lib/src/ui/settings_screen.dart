import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import 'bible_list.dart';
import 'coffee_screen.dart';
import 'help_screen.dart';
import 'modules.dart';
import 'widget_guide_screen.dart';
import 'widget_interval_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Settings',
      children: [
        const Tile(
          title: 'Bible',
          padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: BibleList(),
        ),
        LinkTile(
          icon: Icons.widgets_rounded,
          label: 'Add the verse widget',
          detail: 'Step by step, with pictures',
          onTap: () => openScreen(context, const WidgetGuideScreen()),
        ),
        const WidgetIntervalTile(),
        const CoffeeTile(),
        if (HelpScreen.isReady)
          LinkTile(
            icon: Icons.mail_rounded,
            label: 'Help and contact',
            onTap: () => openScreen(context, const HelpScreen()),
          ),
        LinkTile(
          icon: Icons.privacy_tip_rounded,
          label: 'Privacy',
          onTap: () => openScreen(context, const PrivacyScreen()),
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

/// The same wording as `docs/privacy-policy.md`. Change both together.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Privacy',
    intro: 'This app does not collect any information about you.',
    children: [
      for (final (title, body) in privacyPolicy)
        Tile(
          title: title,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ),
    ],
  );
}

const privacyPolicy = [
  (
    'What stays on your iPhone',
    'Your choices, your saved verses and the chapter you read last are kept '
        'only on your iPhone. We never receive them.',
  ),
  (
    'Payments',
    'Apple handles every payment. The app only learns from Apple whether a '
        'payment went through, and whether you have a subscription from '
        'version 1.4.0 or earlier. We never see your name or payment details.',
  ),
  (
    'Photos',
    'If you save a wallpaper, the app asks to add it to your photos. It cannot '
        'see the photos you already have.',
  ),
  (
    'Writing to us',
    'If you write to us, we see your email address and what you wrote. We use '
        'them only to answer you.',
  ),
  (
    'Sharing and deleting',
    'There are no ads, accounts, trackers or analytics, so there is nothing to '
        'share. Deleting the app removes everything it kept on your iPhone. '
        'It does not cancel a subscription. You can do that in the iPhone '
        'Settings.',
  ),
];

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
              'public domain. The texts come from eBible.org and from '
              'bereanbible.com. On a verse page, “…” marks a verse '
              'that is part of a longer sentence.',
        ),
        part(
          'Explanations',
          'The explanations are our own, some for one verse and most for a '
              "whole passage. They are based on Matthew Henry's "
              'Concise Commentary on the Whole Bible, which is in the public '
              'domain.',
        ),
        if (AppScope.of(context).verses.any((v) => v.study != null))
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
