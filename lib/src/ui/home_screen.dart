import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/books.dart';
import '../data/content.dart';
import '../services/access.dart';
import 'bible_screen.dart';
import 'card_theme.dart';
import 'modules.dart';
import 'saved_screen.dart';
import 'settings_screen.dart';
import 'unlock_screen.dart';
import 'verse_card.dart';
import 'wallpaper_screen.dart';
import 'widget_guide_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pages = PageController(viewportFraction: .88);
  StreamSubscription<String>? _opened;
  AppState? _state;
  String? _wanted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (_state == null) {
      _opened = state.widgets.openedVerses.listen(_openVerse);
    }
    _state = state;
  }

  @override
  void dispose() {
    _opened?.cancel();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _openVerse(String id) async {
    final state = _state!;
    final place = VersePlace.tryParse(id);
    if (place == null || state.cardAt(place) == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (!state.access.isOpen) return;
    // A verse outside the chosen topic is placed in front of the deck.
    setState(() => _wanted = id);
    if (_pages.hasClients) _pages.jumpToPage(0);
  }

  List<Verse> _deck(AppState state) {
    final deck = state.feed(state.topic);
    if (_wanted == null || !state.access.isOpen) return deck;
    final first = state.verses.firstWhere((v) => v.id == _wanted);
    return [first, ...deck.where((v) => v != first)];
  }

  void _push(Widget screen) => openScreen(context, screen);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final deck = _deck(state);
    final access = state.access;
    final open = access.isOpen;
    void offer() => _push(const UnlockScreen());
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Steady(
              padding: const EdgeInsets.fromLTRB(24, 12, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          open ? 'Verses' : "Today's verse",
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        if (access.level != AccessLevel.unlocked)
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(44, 44),
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            onPressed: offer,
                            child: Text(
                              open
                                  ? _daysLeft(access.trialDaysLeft)
                                  : 'Everything is free for 7 days',
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => _push(const SettingsScreen()),
                  ),
                ],
              ),
            ),
            if (open)
              _Steady(
                padding: EdgeInsets.zero,
                child: Pills(
                  padding: const EdgeInsets.only(left: 24, right: 16),
                  options: const {allTopics: 'All', ...topics},
                  chosen: state.topic,
                  onChosen: (t) {
                    setState(() => _wanted = null);
                    state.setTopic(t);
                    if (_pages.hasClients) _pages.jumpToPage(0);
                  },
                ),
              ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: open ? deck.length : 2,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.fromLTRB(6, 16, 6, 20),
                  child: i < deck.length
                      ? _card(state, deck[i])
                      : _OfferCard(
                          theme: verseCardTheme(
                            state.theme.id == 'purple' ? 'blue' : 'purple',
                          ),
                          onTap: offer,
                        ),
                ),
              ),
            ),
            _Steady(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.menu_book_rounded,
                      label: 'Bible',
                      onTap: () {
                        if (!open) return offer();
                        final (:book, :chapter) = state.readingPlace;
                        _push(BibleScreen(book: book, chapter: chapter));
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.bookmark_rounded,
                      label: 'Saved',
                      onTap: () => open ? _push(const SavedScreen()) : offer(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.widgets_rounded,
                      label: 'Widget',
                      onTap: () => _push(const WidgetGuideScreen()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.wallpaper_rounded,
                      label: 'Wallpapers',
                      onTap: () =>
                          open ? _push(const WallpaperScreen()) : offer(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(AppState state, Verse verse) {
    final shown = state.textOf(verse);
    final look = state.lookOf(verse);
    return VerseCard(
      key: ValueKey(verse.id),
      verse: verse,
      text: shown.text,
      source: shown.source,
      theme: look.theme,
      motif: look.motif,
      isSaved: state.isSaved(verse.id),
      onSave: state.access.isOpen ? () => state.toggleSaved(verse.id) : null,
    );
  }

  static String _daysLeft(int days) =>
      days == 1 ? '1 free day left' : '$days free days left';
}

/// The parts around the cards grow only to 1.6 times their size, so that at
/// the largest text sizes there is still room for the card, which scrolls.
class _Steady extends StatelessWidget {
  const _Steady({required this.padding, required this.child});
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.6, child: child),
  );
}

/// A small tile under the cards.
class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Tile(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Column(
        children: [
          Icon(icon, size: 24),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Follows today's verse until the trial is accepted.
class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.theme, required this.onTap});
  final VerseCardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: theme.gradient,
      borderRadius: BorderRadius.circular(30),
    ),
    child: LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, box.maxHeight - 56),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Free for\n7 days',
                style: TextStyle(
                  fontSize: 40,
                  height: 1.08,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  color: theme.ink,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Open every card, both full Bibles, saved verses and wallpapers. After 7 days '
                  'the app locks, and you can buy it once to keep it.',
                  style: TextStyle(fontSize: 18, height: 1.4, color: theme.ink),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.ink,
                  foregroundColor: theme.bottom,
                ),
                onPressed: onTap,
                child: const Text('See how it works'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
