import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../services/access.dart';
import 'modules.dart';
import 'settings_screen.dart';
import 'unlock_screen.dart';
import 'verse_card.dart';
import 'wallpaper_screen.dart';
import 'welcome_sheet.dart';
import 'widget_guide_screen.dart';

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
      if (!state.welcomed) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _welcome());
      }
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

  Future<void> _welcome() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const WelcomeSheet(),
    );
    await _state?.finishWelcome();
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
    if (_wanted == null) return deck;
    final first = state.verses.firstWhere((v) => v.id == _wanted);
    return [first, ...deck.where((v) => v != first)];
  }

  void _push(Widget screen) => openScreen(context, screen);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final deck = _deck(state);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verses',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        if (state.access.level == AccessLevel.trial)
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(44, 44),
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            onPressed: () => _push(const UnlockScreen()),
                            child: Text(_daysLeft(state.access.trialDaysLeft)),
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
            Pills(
              padding: const EdgeInsets.only(left: 24, right: 16),
              options: const {allTopics: 'All', ...topics},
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
                itemCount: deck.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.fromLTRB(6, 16, 6, 20),
                  child: _card(state, deck[i]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.widgets_rounded,
                      label: 'Widget',
                      onTap: () => _push(const WidgetGuideScreen()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.wallpaper_rounded,
                      label: 'Wallpapers',
                      onTap: () => _push(const WallpaperScreen()),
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
    );
  }

  static String _daysLeft(int days) =>
      days == 1 ? '1 free day left' : '$days free days left';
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
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    ),
  );
}
