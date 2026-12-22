import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../services/access.dart';
import 'card_theme.dart';
import 'settings_screen.dart';
import 'unlock_screen.dart';
import 'verse_card.dart';
import 'wallpaper_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _pages = PageController(viewportFraction: .88);
  StreamSubscription<String>? _opened;
  AppState? _state;
  String? _wanted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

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
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _state?.access.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _opened?.cancel();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _openVerse(String id) async {
    final state = _state!;
    if (!state.verses.any((v) => v.id == id)) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    // A verse outside the chosen topic is placed in front of the deck.
    setState(() => _wanted = id);
    if (_pages.hasClients) _pages.jumpToPage(0);
  }

  List<Verse> _deck(AppState state) {
    final deck = state.deck;
    if (_wanted == null || !state.access.isOpen) return deck;
    final first = state.verses.firstWhere((v) => v.id == _wanted);
    return [first, ...deck.where((v) => v != first)];
  }

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final deck = _deck(state);
    final open = state.access.isOpen;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      open ? 'Verses' : "Today's verse",
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Wallpapers',
                    icon: const Icon(Icons.wallpaper_outlined),
                    onPressed: () => _push(
                      open ? const WallpaperScreen() : const UnlockScreen(),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () => _push(const SettingsScreen()),
                  ),
                ],
              ),
            ),
            if (open)
              _Topics(
                chosen: state.topic,
                onChosen: (t) {
                  setState(() => _wanted = null);
                  state.setTopic(t);
                  if (_pages.hasClients) _pages.jumpToPage(0);
                },
              ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: open ? deck.length : 2,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.fromLTRB(7, 14, 7, 28),
                  child: i < deck.length
                      ? _card(state, deck[i])
                      : _LockedCard(
                          theme: state.theme,
                          level: state.access.level,
                          onTap: () => _push(const UnlockScreen()),
                        ),
                ),
              ),
            ),
            if (state.access.level == AccessLevel.trial)
              TextButton(
                onPressed: () => _push(const UnlockScreen()),
                child: Text(_daysLeft(state.access.trialDaysLeft)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(AppState state, Verse verse) {
    final shown = state.textOf(verse);
    return VerseCard(
      key: ValueKey(verse.id),
      verse: verse,
      text: shown.text,
      source: shown.source,
      theme: state.theme,
    );
  }

  static String _daysLeft(int days) =>
      days == 1 ? '1 day left in your trial' : '$days days left in your trial';
}

class _Topics extends StatelessWidget {
  const _Topics({required this.chosen, required this.onChosen});
  final String chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        for (final MapEntry(:key, :value) in {
          allTopics: 'All',
          ...topics,
        }.entries)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(value),
              showCheckmark: false,
              selected: key == chosen,
              onSelected: (_) => onChosen(key),
            ),
          ),
      ],
    ),
  );
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({
    required this.theme,
    required this.level,
    required this.onTap,
  });
  final VerseCardTheme theme;
  final AccessLevel level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ended = level == AccessLevel.ended;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: theme.gradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 40, color: theme.accent),
            const SizedBox(height: 20),
            Text(
              ended
                  ? 'Your trial has ended'
                  : 'There are more cards to explore',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'EBGaramond',
                fontSize: 28,
                height: 1.2,
                color: theme.ink,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'A new verse is free every day. All cards, topics, colors and '
              'wallpapers open with ${ended ? 'one payment' : 'the free trial'}.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, height: 1.4, color: theme.ink),
            ),
            const SizedBox(height: 26),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.accent,
                foregroundColor: theme.bottom.computeLuminance() > .4
                    ? const Color(0xFFFFFFFF)
                    : theme.bottom,
              ),
              onPressed: onTap,
              child: Text(ended ? 'Unlock everything' : 'See the free trial'),
            ),
          ],
        ),
      ),
    );
  }
}
