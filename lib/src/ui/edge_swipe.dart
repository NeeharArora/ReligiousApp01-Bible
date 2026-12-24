import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Lets a page scroll inside, while a swipe that goes on past its top or
/// bottom edge moves the pages around it.
class EdgeSwipe extends StatefulWidget {
  const EdgeSwipe({super.key, required this.child});
  final Widget child;

  @override
  State<EdgeSwipe> createState() => _EdgeSwipeState();
}

class _EdgeSwipeState extends State<EdgeSwipe> {
  Drag? _drag;

  /// How far the finger has moved the pages, from where they rested.
  double _moved = 0;

  @override
  void dispose() {
    _drag?.cancel();
    super.dispose();
  }

  void _stop([DragEndDetails? end]) {
    final drag = _drag;
    _drag = null;
    _moved = 0;
    end == null ? drag?.cancel() : drag?.end(end);
  }

  void _move(DragUpdateDetails finger, double by) {
    if (_drag == null) {
      final pages = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
      if (pages == null) return;
      _drag = pages.drag(
        DragStartDetails(globalPosition: finger.globalPosition),
        () => _drag = null,
      );
    }
    // Turning back stops where the pages rested; the text scrolls from there.
    final back = _moved != 0 && _moved.sign != by.sign;
    final step = back && by.abs() > _moved.abs() ? -_moved : by;
    _moved += step;
    _drag?.update(
      DragUpdateDetails(
        globalPosition: finger.globalPosition,
        sourceTimeStamp: finger.sourceTimeStamp,
        delta: Offset(0, step),
        primaryDelta: step,
      ),
    );
    if (_moved == 0) _stop();
  }

  bool _heard(ScrollNotification scroll) {
    if (scroll.metrics.axis != Axis.vertical) return false;
    switch (scroll) {
      case OverscrollNotification(:final dragDetails?):
        _move(dragDetails, -scroll.overscroll);
      case ScrollUpdateNotification(:final dragDetails?) when _drag != null:
        _move(dragDetails, dragDetails.primaryDelta ?? 0);
      case ScrollUpdateNotification() when _drag != null:
        _stop();
      case ScrollEndNotification(:final dragDetails) when _drag != null:
        _stop(dragDetails);
    }
    // The pages around must not mistake this for their own scrolling.
    return true;
  }

  @override
  Widget build(BuildContext context) => NotificationListener(
    onNotification: _heard,
    child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context)
          .copyWith(physics: const ClampingScrollPhysics(), overscroll: false),
      child: widget.child,
    ),
  );
}
