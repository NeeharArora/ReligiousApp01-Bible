import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/books.dart';
import '../data/content.dart';
import 'books_page.dart';
import 'card_theme.dart';
import 'menu_screen.dart';
import 'modules.dart';
import 'swipe_arrow.dart';
import 'verse_page.dart';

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
  static const _books = 'books';
  static const _tabs = {allTopics: 'For you', _books: 'Books', ...topics};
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
  bool? _usedWholeBible;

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
    // The choice under Verses in the menu changes "For you".
    final usesWholeBible = AppScope.of(context).usesWholeBible;
    if (usesWholeBible == _usedWholeBible) return;
    if (_usedWholeBible != null) {
      _places.remove(allTopics);
      _round++;
    }
    _usedWholeBible = usesWholeBible;
    _readFeeds();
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
    for (final topic in [allTopics, ...topics.keys]) {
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
        final old = before[topic]!;
        _places[topic] = _feeds[topic]!.indexOf(old[page % old.length]);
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
    setState(() {
      final feed = _feeds[allTopics]!;
      if (_state.usesWholeBible || !feed.contains(verse)) {
        // It comes first, and the rest follows as before.
        _feeds[allTopics] = [
          verse,
          for (final v in _state.feed(allTopics))
            if (v != verse) v,
        ];
        _places[allTopics] = 0;
      } else {
        _places[allTopics] = feed.indexOf(verse);
      }
      _round++;
    });
    _tab.index = _forYou;
  }

  /// The next opening goes on after the furthest verse of this one. The first
  /// page is today's verse, which stands outside that order.
  void _shown(int page, Verse verse) {
    if (page <= (_furthest[_round] ?? 0)) return;
    _furthest[_round] = page;
    if (page < _feeds[allTopics]!.length && verse.id != _today) {
      unawaited(_state.passed(verse));
    }
  }

  final _furthest = <int, int>{};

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
                  if (topic == _books)
                    BooksPage(lessons: _lessons)
                  else
                    VerseFeed(
                      key: ValueKey(topic),
                      topic: topic,
                      verses: _feeds[topic]!,
                      places: _places,
                      lessons: _lessons,
                      onShown: topic == allTopics && _state.usesWholeBible
                          ? _shown
                          : null,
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

/// The verses of one topic or book, a page each. A topic starts again after its
/// last verse, a book ends there.
class VerseFeed extends StatefulWidget {
  const VerseFeed({
    super.key,
    required this.topic,
    required this.verses,
    required this.places,
    required this.lessons,
    this.onShown,
    this.hasEnd = false,
  });

  final String topic;
  final List<Verse> verses;

  /// Where each topic was left. This one starts there and keeps it up to date.
  final Map<String, int> places;
  final SwipeLessons lessons;

  /// Told about every page the person turns to.
  final void Function(int page, Verse verse)? onShown;
  final bool hasEnd;

  @override
  State<VerseFeed> createState() => _VerseFeedState();
}

class _VerseFeedState extends State<VerseFeed> {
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
    widget.onShown?.call(page, widget.verses[page % widget.verses.length]);
  }

  bool _isLast(int page) => widget.hasEnd && page == widget.verses.length - 1;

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
  Widget _arrow(int page, VerseCardTheme theme, bool isTall) {
    return SwipeArrow(
      page: page,
      current: _current,
      lessons: widget.lessons,
      accent: easyOn(Theme.of(context).colorScheme.surface, theme),
      isTall: isTall,
      onNext: _isLast(page) ? null : () => _turnTo(page + 1),
      onPrevious: page == 0 ? null : () => _turnTo(page - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verses = widget.verses;
    final state = AppScope.of(context);
    final pages = PageView.builder(
      controller: _pages,
      scrollDirection: Axis.vertical,
      physics: _OnePerSwipe(_turn),
      pageSnapping: false,
      // Prepares the pages beside this one, so that swiping never waits.
      allowImplicitScrolling: true,
      onPageChanged: _turned,
      itemCount: widget.hasEnd ? verses.length : null,
      itemBuilder: (context, page) {
        final verse = verses[page % verses.length];
        return VersePage(
          verse: verse,
          topic: widget.topic,
          // A new person must notice the first one at once.
          prefersTall: page == 0 && widget.lessons.isNew,
          arrow: (isTall) => _arrow(
            page,
            state.lookOf(verse, topic: widget.topic).theme,
            isTall,
          ),
          onNext: _isLast(page) ? null : () => _turnTo(page + 1),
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
