import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/books.dart';
import '../data/content.dart';
import 'card_theme.dart';
import 'menu_screen.dart';
import 'modules.dart';
import 'swipe_arrow.dart';
import 'unlock_screen.dart';
import 'verse_page.dart';
import 'verse_screen.dart';

/// The app's only main screen. Tabs from side to side, and in every topic one
/// verse per swipe, up and down.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.wanted});

  /// The id of a verse to go to, from the Home Screen widget. Set back to null
  /// when it has been dealt with.
  final ValueNotifier<String?> wanted;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _tabs = {allTopics: 'For you', ...topics};
  static const _forYou = 1;

  late final _tab = TabController(
    length: _tabs.length + 1,
    initialIndex: _forYou,
    // With reduced motion the tabs change at once.
    animationDuration: wantsCalm(context) ? Duration.zero : null,
    vsync: this,
  );

  /// The verses of each tab. They change only when the app returns on a new
  /// day, never while someone reads.
  final _feeds = <String, List<Verse>>{};
  String? _today;

  /// The page each tab was left on. A new [_round] makes the tabs go there, and
  /// ends any swipe between them.
  final _places = <String, int>{};
  int _round = 0;

  final _lessons = SwipeLessons();

  AppState get _state =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.wanted.addListener(_openWanted);
    if (widget.wanted.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openWanted());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_today == null) _readFeeds();
  }

  @override
  void dispose() {
    widget.wanted.removeListener(_openWanted);
    WidgetsBinding.instance.removeObserver(this);
    _tab.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _greetNewDay();
  }

  void _readFeeds() {
    _today = _state.dailyVerse.id;
    for (final topic in _tabs.keys) {
      _feeds[topic] = _state.feed(topic);
    }
  }

  /// On a new day, goes to today's verse. The topics stay where they were.
  void _greetNewDay() {
    if (_state.dailyVerse.id == _today) return;
    setState(() {
      final before = Map.of(_feeds);
      _readFeeds();
      for (final MapEntry(key: topic, value: page) in _places.entries) {
        final old = before[topic]!, now = _feeds[topic]!;
        _places[topic] = page < old.length || _state.access.isOpen
            ? now.indexOf(old[page % old.length])
            : now.length;
      }
      _places[allTopics] = 0;
      _round++;
    });
    _tab.index = _forYou;
  }

  /// Opens the verse that was tapped on the Home Screen widget.
  void _openWanted() {
    final place = VersePlace.tryParse(widget.wanted.value ?? '');
    widget.wanted.value = null;
    final verse = place == null ? null : _state.cardAt(place);
    if (!mounted || verse == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    _greetNewDay();
    final page = _feeds[allTopics]!.indexOf(verse);
    if (page >= 0) {
      setState(() {
        _places[allTopics] = page;
        _round++;
      });
      _tab.index = _forYou;
    } else if (_state.canOpen(verse)) {
      openScreen(context, VerseScreen(verse: verse));
    }
  }

  void _goTo(String topic) =>
      _tab.animateTo(_tabs.keys.toList().indexOf(topic) + _forYou);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      body: Column(
        children: [
          _Tabs(controller: _tab, labels: ['Menu', ..._tabs.values]),
          Expanded(
            child: TabBarView(
              key: ValueKey(_round),
              controller: _tab,
              physics: const _Crisp(),
              children: [
                MenuPage(onTopic: _goTo),
                for (final topic in _tabs.keys)
                  _TopicFeed(
                    key: ValueKey(topic),
                    topic: topic,
                    verses: _feeds[topic]!,
                    places: _places,
                    lessons: _lessons,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The near-black bar on top.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.controller, required this.labels});
  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => Material(
    color: barColor,
    child: SafeArea(
      bottom: false,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.6,
        child: TabBar(
          controller: controller,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          labelPadding: const EdgeInsets.symmetric(horizontal: 13),
          labelColor: Colors.white,
          unselectedLabelColor: barQuiet,
          labelStyle: _style,
          unselectedLabelStyle: _style,
          dividerHeight: 0,
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorAnimation: TabIndicatorAnimation.linear,
          indicator: const UnderlineTabIndicator(
            borderSide: BorderSide(color: barGold, width: 3),
          ),
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          tabs: [for (final label in labels) Tab(height: 46, text: label)],
        ),
      ),
    ),
  );

  static const _style = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
}

/// The verses of one topic, a page each. Once everything is open they start
/// again after the last one; before that the offer comes last.
class _TopicFeed extends StatefulWidget {
  const _TopicFeed({
    super.key,
    required this.topic,
    required this.verses,
    required this.places,
    required this.lessons,
  });

  final String topic;
  final List<Verse> verses;

  /// Where each topic was left. This one starts there and keeps it up to date.
  final Map<String, int> places;
  final SwipeLessons lessons;

  @override
  State<_TopicFeed> createState() => _TopicFeedState();
}

class _TopicFeedState extends State<_TopicFeed> {
  late final _pages = PageController(
    initialPage: widget.places[widget.topic] ?? 0,
    // The feed screen remembers the place itself.
    keepPage: false,
  );

  late final _turn = _Turn(_pages.initialPage);
  late final _current = ValueNotifier(_pages.initialPage);

  Timer? _nudge;
  bool _wasTouched = false;

  @override
  void initState() {
    super.initState();
    widget.lessons.ready.then((_) {
      if (!mounted) return;
      setState(() {});
      if (widget.topic == allTopics) _planNudge();
    });
  }

  @override
  void dispose() {
    _nudge?.cancel();
    _current.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _planNudge() {
    if (_wasTouched ||
        _current.value != 0 ||
        wantsCalm(context) ||
        MediaQuery.accessibleNavigationOf(context) ||
        !widget.lessons.takeNudge()) {
      return;
    }
    _nudge = Timer(const Duration(milliseconds: 1500), _nudgePage);
  }

  /// Lifts the first page a little, once ever, so that the next one looks out
  /// from below. Any touch ends it, and the page settles by itself.
  Future<void> _nudgePage() async {
    if (_pages.offset != 0 || !TickerMode.valuesOf(context).enabled) return;
    await _pages.animateTo(
      56,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
    if (!mounted || _wasTouched) return;
    await _pages.animateTo(
      0,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
  }

  void _touched(_) {
    _wasTouched = true;
    _nudge?.cancel();
  }

  void _turned(int page) {
    widget.places[widget.topic] = page;
    widget.lessons.turned();
    _current.value = page;
  }

  void _turnTo(int page) {
    _turn.goal = page;
    if (wantsCalm(context)) return _pages.jumpToPage(page);
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// The arrow of a page. It takes the page's color where that is easy to see.
  Widget _arrow(int page, int? last, VerseCardTheme theme, bool isTall) {
    final colors = Theme.of(context).colorScheme;
    final ground = colors.surface.computeLuminance();
    final accent = [theme.top, theme.bottom].firstWhere((color) {
      final light = color.computeLuminance();
      return (max(light, ground) + .05) / (min(light, ground) + .05) >= 4.5;
    }, orElse: () => colors.onSurface);
    return SwipeArrow(
      page: page,
      current: _current,
      lessons: widget.lessons,
      accent: accent,
      isTall: isTall,
      words: page + 1 == last
          ? 'Swipe up for more'
          : 'Swipe up for the next verse',
      onNext: () => _turnTo(page + 1),
      onPrevious: page == 0 ? null : () => _turnTo(page - 1),
    );
  }

  /// The offer is the last page, so its arrow points down. The strip above the
  /// offer continues its color.
  Widget _offer(int page) {
    final theme = verseCardTheme('purple');
    return Column(
      children: [
        Container(
          color: theme.top,
          padding: const EdgeInsets.only(top: 6),
          width: double.infinity,
          child: SwipeArrow(
            page: page,
            current: _current,
            lessons: widget.lessons,
            accent: theme.ink,
            color: theme.ink,
            onPrevious: () => _turnTo(page - 1),
          ),
        ),
        // It hands swipes past its own edges on to these pages itself.
        Expanded(
          child: OfferPage(
            topic: widget.topic == allTopics ? null : widget.topic,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final verses = widget.verses;
    final state = AppScope.of(context);
    final isOpen = state.access.isOpen;
    final last = isOpen ? null : verses.length;
    final pages = PageView.builder(
      controller: _pages,
      scrollDirection: Axis.vertical,
      physics: _OnePerSwipe(_turn),
      pageSnapping: false,
      // Prepares the pages beside this one, so that swiping never waits.
      allowImplicitScrolling: true,
      itemCount: last == null ? null : last + 1,
      onPageChanged: _turned,
      itemBuilder: (context, page) {
        if (page == last) return _offer(page);
        final verse = verses[page % verses.length];
        return VersePage(
          verse: verse,
          topic: widget.topic,
          // A new person must notice the first one at once.
          prefersTall: page == 0 && widget.lessons.isNew,
          arrow: (isTall) => _arrow(
            page,
            last,
            state.lookOf(verse, topic: widget.topic).theme,
            isTall,
          ),
          onNext: () => _turnTo(page + 1),
          onPrevious: page == 0 ? null : () => _turnTo(page - 1),
        );
      },
    );
    return NotificationListener<ScrollStartNotification>(
      onNotification: (start) {
        if (start.depth == 0) _turn.begin(start.metrics);
        return false;
      },
      child: Listener(onPointerDown: _touched, child: pages),
    );
  }
}

/// Settles on a page quickly, like a firm click.
class _Crisp extends ScrollPhysics {
  const _Crisp({super.parent});

  @override
  _Crisp applyTo(ScrollPhysics? ancestor) =>
      _Crisp(parent: buildParent(ancestor));

  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: .5, stiffness: 260, ratio: 1.05);
}

/// Where the last swipe leads, and where the finger took over from it.
class _Turn {
  _Turn(this.goal);
  int goal;
  late int from = goal;
  double start = 0;

  void begin(ScrollMetrics pages) {
    from = goal;
    start = pages.pixels;
  }
}

/// Every swipe moves on by one page from where the last one leads, also when
/// that one is still moving. Flutter's own [PageScrollPhysics] goes by the
/// position on the screen, so it loses the second of two quick swipes.
class _OnePerSwipe extends _Crisp {
  const _OnePerSwipe(this.turn, {super.parent});
  final _Turn turn;

  @override
  _OnePerSwipe applyTo(ScrollPhysics? ancestor) =>
      _OnePerSwipe(turn, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics pages, double velocity) {
    final ScrollMetrics(:pixels, :viewportDimension) = pages;
    final tolerance = toleranceFor(pages);
    final goal = velocity.abs() <= tolerance.velocity
        ? (pixels / viewportDimension).round()
        : velocity > 0
        ? turn.from + (pixels > turn.start ? 1 : 0)
        : turn.from - (pixels < turn.start ? 1 : 0);
    final target = (goal * viewportDimension).clamp(
      pages.minScrollExtent,
      pages.maxScrollExtent,
    );
    turn.goal = (target / viewportDimension).round();
    // Beyond the first or last page, it springs back as everywhere else.
    if (pages.outOfRange) {
      return super.createBallisticSimulation(pages, velocity);
    }
    if (target == pixels) return null;
    return ScrollSpringSimulation(
      spring,
      pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
