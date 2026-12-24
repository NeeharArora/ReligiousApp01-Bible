import 'package:flutter/widgets.dart';

/// Measuring text takes a moment, so the sizes found last are kept. Turning
/// back to a page, or rebuilding it, then costs nothing.
final _known = <(String, TextStyle, double, double, double), double?>{};
const _kept = 400;

/// The style that a [Text] with [style] really gets here, also when the person
/// has chosen bold text on the iPhone.
TextStyle shownStyle(BuildContext context, TextStyle style) {
  final full = DefaultTextStyle.of(context).style.merge(style);
  return MediaQuery.boldTextOf(context)
      ? full.merge(const TextStyle(fontWeight: FontWeight.bold))
      : full;
}

/// The largest font size, from the one in [style] down to [smallest], at which
/// [text] fits into [box] without breaking a word. Null when none does.
double? fittingSize(String text, TextStyle style, Size box, double smallest) {
  final key = (text, style, box.width, box.height, smallest);
  if (_known.containsKey(key)) return _known[key];
  final painter = TextPainter(textDirection: TextDirection.ltr);
  bool fits(double size) {
    painter
      ..text = TextSpan(text: text, style: sized(style, size))
      ..layout(maxWidth: box.width);
    return painter.height <= box.height &&
        painter.minIntrinsicWidth <= box.width;
  }

  // Halving the range, in steps of half a point.
  var low = (smallest * 2).ceil(), high = (style.fontSize! * 2).floor();
  double? found;
  if (fits(high / 2)) {
    found = high / 2;
  } else {
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (fits(middle / 2)) {
        found = middle / 2;
        low = middle + 1;
      } else {
        high = middle;
      }
    }
  }
  painter.dispose();
  if (_known.length >= _kept) _known.remove(_known.keys.first);
  return _known[key] = found;
}

/// [style] at another size, with its letter spacing in proportion.
TextStyle sized(TextStyle style, double size) => style.copyWith(
  fontSize: size,
  letterSpacing: (style.letterSpacing ?? 0) * size / style.fontSize!,
);
