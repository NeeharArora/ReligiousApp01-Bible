import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modules.dart';

/// What the person has learned about swiping. Kept only on the phone.
class SwipeLessons {
  /// After this many turned pages, nobody needs the words anymore.
  static const enough = 3;
  static const turnsKey = 'swipe_turns', nudgedKey = 'swipe_nudged';

  SharedPreferences? _prefs;
  bool _isNew = false, _canRemind = false;

  late final Future<void> ready = SharedPreferences.getInstance().then((prefs) {
    _prefs = prefs;
    _isNew = turns < enough;
    _canRemind = !_isNew;
  });

  bool get isReady => _prefs != null;

  /// Whether there was something left to learn when the app opened.
  bool get isNew => _isNew;

  int get turns => _prefs?.getInt(turnsKey) ?? 0;
  bool get isDone => turns >= enough;

  void turned() {
    if (!isDone) _prefs?.setInt(turnsKey, turns + 1);
  }

  /// True a single time, for someone who has never turned a page.
  bool takeNudge() {
    final prefs = _prefs;
    if (prefs == null || turns > 0 || prefs.containsKey(nudgedKey)) {
      return false;
    }
    prefs.setBool(nudgedKey, true);
    return true;
  }

  /// True once after each opening, for someone who learned it earlier.
  bool takeReminder() {
    final can = _canRemind;
    _canRemind = false;
    return can;
  }
}

enum _Hint { none, quiet, up, both }

/// The animated sign that pages turn up and down. It says so in words until
/// the person has done it a few times, and stays as a small arrow. A tap turns
/// the page too.
class SwipeArrow extends StatefulWidget {
  const SwipeArrow({
    super.key,
    required this.page,
    required this.current,
    required this.lessons,
    required this.accent,
    this.color,
    this.words = 'Swipe up for the next verse',
    this.isTall = false,
    this.onNext,
    this.onPrevious,
  });

  final int page;

  /// The page that is on screen. The arrow only moves on that one.
  final ValueListenable<int> current;
  final SwipeLessons lessons;

  /// The colors of the large and of the small arrow.
  final Color accent;
  final Color? color;

  /// Said on a page that has none before it.
  final String words;

  /// Whether the words stand below the arrow, or beside it.
  final bool isTall;

  /// The arrow points only where a page follows.
  final VoidCallback? onNext, onPrevious;

  static double _fontSize(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4).scale(14);

  static double _arrowHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).height <= 690 ? 25 : 38;

  /// Never depends on what is shown, so nothing jumps when the words go.
  static const lowHeight = 28.0;
  static double tallHeight(BuildContext context) =>
      _arrowHeight(context) + _fontSize(context) * 1.25 + 8;

  @override
  State<SwipeArrow> createState() => _SwipeArrowState();
}

class _SwipeArrowState extends State<SwipeArrow>
    with SingleTickerProviderStateMixin {
  static const _step = Duration(milliseconds: 1500);

  late final _motion = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isCompleted) _rest();
    });
  late final AppLifecycleListener _lifecycle;

  var _hint = _Hint.none;
  var _steps = 1;
  bool _isInFront = true, _isShown = false, _calm = false;
  Timer? _next, _reminder;

  @override
  void initState() {
    super.initState();
    widget.current.addListener(_changed);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _isInFront = false;
        _changed();
      },
      onShow: () {
        _isInFront = true;
        _changed();
      },
    );
    if (!widget.lessons.isReady) widget.lessons.ready.then((_) => _changed());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void dispose() {
    widget.current.removeListener(_changed);
    _lifecycle.dispose();
    _next?.cancel();
    _reminder?.cancel();
    _motion.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(_update);
  }

  /// Starts when the page comes on screen, and stops when it leaves, is
  /// covered by another screen, or the app goes to the background.
  void _update() {
    final isShown =
        widget.lessons.isReady &&
        _isInFront &&
        widget.current.value == widget.page &&
        TickerMode.valuesOf(context).enabled;
    final calm = wantsCalm(context);
    if (_hint == _Hint.none && widget.lessons.isReady) _hint = _Hint.quiet;
    if (isShown == _isShown && calm == _calm) return;
    _isShown = isShown;
    _calm = calm;
    _next?.cancel();
    _reminder?.cancel();
    _motion.reset();
    if (!isShown) return;
    _hint = widget.lessons.isDone || widget.onNext == null
        ? _Hint.quiet
        : widget.onPrevious == null
        ? _Hint.up
        : _Hint.both;
    _play();
    if (_hint == _Hint.quiet && widget.page == 0) {
      _reminder = Timer(const Duration(seconds: 6), () {
        if (!widget.lessons.takeReminder()) return;
        setState(() => _hint = _Hint.up);
        _play();
      });
    }
  }

  void _play() {
    _next?.cancel();
    _steps = _hint == _Hint.quiet ? 1 : 3;
    if (_calm) {
      // The arrow keeps still. "Up or down" still goes after a while.
      if (_hint == _Hint.both) _next = Timer(_step * 3, _rest);
      return;
    }
    _motion
      ..duration = _step * _steps
      ..forward(from: 0);
  }

  /// A pause between the moves saves power.
  void _rest() {
    if (_hint == _Hint.both) {
      setState(() => _hint = _Hint.quiet);
      if (_calm) return;
    }
    _next = Timer(
      _hint == _Hint.quiet
          ? const Duration(seconds: 4)
          : const Duration(milliseconds: 900),
      _play,
    );
  }

  void _tap(TapUpDetails tap, double width) {
    final isDown =
        widget.onNext == null ||
        _hint == _Hint.both && tap.localPosition.dx > width / 2;
    (isDown ? widget.onPrevious : widget.onNext)?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final height = widget.isTall
        ? SwipeArrow.tallHeight(context)
        : SwipeArrow.lowHeight;
    final isQuiet = _hint == _Hint.quiet;
    final font = SwipeArrow._fontSize(context);
    final width = isQuiet ? 88.0 : MediaQuery.sizeOf(context).width * .8;
    Widget arrow({bool isDown = false}) => RepaintBoundary(
      child: CustomPaint(
        size: Size(
          44,
          widget.isTall && !isQuiet ? SwipeArrow._arrowHeight(context) : 25,
        ),
        painter: _Chevrons(
          motion: _motion,
          steps: _steps,
          color: isQuiet
              ? widget.color ?? colors.onSurfaceVariant
              : widget.accent,
          isSmall: isQuiet,
          isDown: isDown,
        ),
      ),
    );
    final isBoth = _hint == _Hint.both;
    Widget hint() {
      final words = Text(
        isBoth ? 'Swipe up or down' : widget.words,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
        style: TextStyle(
          fontSize: font,
          height: 1.25,
          letterSpacing: -.1,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      );
      if (widget.isTall) {
        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [arrow(), if (isBoth) arrow(isDown: true)],
            ),
            words,
          ],
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          arrow(),
          words,
          arrow(isDown: isBoth),
        ],
      );
    }

    // VoiceOver has its own way to turn the page, on the verse.
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) => _tap(tap, width),
            child: SizedBox(
              width: width,
              height: height,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: switch (_hint) {
                  _Hint.none => const SizedBox(),
                  // At the same distance from the bar in both heights.
                  _Hint.quiet => Align(
                    key: ValueKey(_hint),
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      height: SwipeArrow.lowHeight,
                      child: Center(
                        child: arrow(isDown: widget.onNext == null),
                      ),
                    ),
                  ),
                  _ => OverflowBox(
                    key: ValueKey(_hint),
                    maxWidth: MediaQuery.sizeOf(context).width,
                    child: hint(),
                  ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Arrows that glide one place on with every step: the first fades away and a
/// new one follows. A step ends as it began, so it can stop after each.
class _Chevrons extends CustomPainter {
  _Chevrons({
    required this.motion,
    required this.steps,
    required this.color,
    required this.isSmall,
    required this.isDown,
  }) : super(repaint: motion);

  final Animation<double> motion;
  final int steps;
  final Color color;
  final bool isSmall, isDown;

  static const _glide = Interval(.04, .92, curve: Curves.easeInOutQuad);

  @override
  void paint(Canvas canvas, Size size) {
    final time = motion.value * steps;
    final moved = _glide.transform(time - time.floor());
    final way = isDown ? -1 : 1;
    final x = size.width / 2;
    final gap = isSmall ? 9.0 : size.height * .32;
    final half = isSmall ? 9.0 : size.height * .2 + 8.5;
    final rise = half * .55;
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSmall ? 2.4 : half * .24
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Place 1 is the front one, 0 follows it.
    for (var i = isSmall ? 0 : -1; i <= 1; i++) {
      final place = i + moved;
      final double alpha = place > 1
          ? max(0, 1 - (place - 1) * 1.4)
          : isSmall
          ? place * place
          : place > 0
          ? .4 + .6 * place
          : .4 * (1 + place);
      if (alpha <= 0) continue;
      final y =
          size.height / 2 -
          way * ((place - (isSmall ? 1 : .5)) * gap + rise / 2);
      canvas.drawPath(
        Path()
          ..moveTo(x - half, y + way * rise)
          ..lineTo(x, y)
          ..lineTo(x + half, y + way * rise),
        brush..color = color.withValues(alpha: color.a * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_Chevrons old) =>
      old.steps != steps ||
      old.color != color ||
      old.isSmall != isSmall ||
      old.isDown != isDown;
}
