import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../app_state.dart';
import '../data/content.dart';
import '../services/access.dart';
import 'bible_screen.dart';
import 'card_theme.dart';
import 'colors_screen.dart';
import 'modules.dart';
import 'saved_screen.dart';
import 'settings_screen.dart';
import 'unlock_screen.dart';
import 'wallpaper_screen.dart';
import 'widget_guide_screen.dart';

/// The first tab: everything that is not a verse to swipe through.
class MenuPage extends StatelessWidget {
  const MenuPage({super.key, required this.onTopic});

  /// Goes to the tab of a topic.
  final ValueChanged<String> onTopic;

  /// How many saved verses are listed here before "See all".
  static const _shortList = 3;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final saved = state.saved;
    void open(Widget screen) => openScreen(context, screen);

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
      child: Semantics(
        header: true,
        child: Text(label, style: text.titleMedium?.copyWith(fontSize: 18)),
      ),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        18,
        20,
        18,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 16),
          child: Semantics(
            header: true,
            child: Text(
              appName,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.4),
              style: text.headlineMedium?.copyWith(fontSize: 32),
            ),
          ),
        ),
        _Grid(
          columns: scale > 2.2
              ? 1
              : scale > 1.3
              ? 2
              : 3,
          children: [
            _Way(
              Icons.auto_stories_outlined,
              'Bible',
              () => open(_bible(state)),
            ),
            _Way(
              Icons.widgets_outlined,
              'Widget',
              () => open(const WidgetGuideScreen()),
            ),
            _Way(
              Icons.wallpaper_outlined,
              'Wallpapers',
              () => open(const WallpaperScreen()),
            ),
            _Way(
              Icons.palette_outlined,
              'Colors',
              () => open(const ColorsScreen()),
            ),
            _Way(
              Icons.tune_rounded,
              'Settings',
              () => open(const SettingsScreen()),
            ),
          ],
        ),
        if (state.access.level != AccessLevel.unlocked)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _TrialTile(access: state.access),
          ),
        heading('Saved verses'),
        if (saved.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Tap the bookmark on a verse to keep it here.',
              style: text.bodyLarge?.copyWith(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final place in saved.take(_shortList))
          Padding(
            key: ValueKey('saved-${place.id}'),
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              button: true,
              child: Tile(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                onTap: () => openPlace(context, state, place),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.reference,
                      style: text.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.textAt(place).text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyLarge?.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (saved.length > _shortList)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () => open(const SavedScreen()),
              child: Text('See all ${saved.length}'),
            ),
          ),
        heading('Topics'),
        _Grid(
          columns: scale > 1.8 ? 1 : 2,
          children: [
            for (final (i, topic) in topics.entries.indexed)
              _TopicTile(
                label: topic.value,
                theme: verseCardThemes[i % verseCardThemes.length],
                onTap: () => onTopic(topic.key),
              ),
          ],
        ),
      ],
    );
  }

  /// The chapter that was open last, or the one around the first free verse
  /// when that chapter is not open.
  static Widget _bible(AppState state) {
    final (:book, :chapter) = state.readingPlace;
    if (state.canReadChapter(book, chapter)) {
      return BibleScreen(book: book, chapter: chapter);
    }
    final free = state.feed(allTopics).first;
    return BibleScreen(book: free.book, chapter: free.chapter);
  }
}

/// Rows of equally wide tiles. The tiles in a row are equally high.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      for (var row = 0; row < children.length; row += columns)
        IntrinsicHeight(
          child: Row(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = row; i < row + columns; i++)
                Expanded(
                  child: i < children.length ? children[i] : const SizedBox(),
                ),
            ],
          ),
        ),
    ],
  );
}

/// A tile that leads to another screen.
class _Way extends StatelessWidget {
  const _Way(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Tile(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
      child: Column(
        children: [
          Icon(icon, size: 24),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 14),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Where the free trial stands. Opens the offer.
class _TrialTile extends StatelessWidget {
  const _TrialTile({required this.access});
  final Access access;

  @override
  Widget build(BuildContext context) {
    final days = access.trialDaysLeft;
    final (label, detail) = switch (access.level) {
      AccessLevel.notStarted => (
        'Free for 7 days',
        'Try all the verses and both Bibles',
      ),
      AccessLevel.trial => (
        days == 1
            ? '1 day left in your trial'
            : '$days days left in your trial',
        'Buy once to keep everything',
      ),
      _ => ('Open the full app', 'Pay once, no subscription'),
    };
    return LinkTile(
      key: const ValueKey('trial'),
      icon: Icons.lock_open_rounded,
      label: label,
      detail: detail,
      onTap: () => openScreen(context, const UnlockScreen()),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.label,
    required this.theme,
    required this.onTap,
  });
  final String label;
  final VerseCardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(16);
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: theme.gradient,
            borderRadius: corners,
            // Keeps the white tile visible on a white page.
            border: Border.all(
              color:
                  math.min(
                        theme.bottom.computeLuminance(),
                        Theme.of(context).colorScheme.surface
                            .computeLuminance(),
                      ) >
                      .85
                  ? Theme.of(context).colorScheme.outlineVariant
                  : Colors.transparent,
            ),
          ),
          child: InkWell(
            borderRadius: corners,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.2,
                        color: theme.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
