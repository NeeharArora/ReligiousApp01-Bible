import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A color set for the cards, the wallpapers and the widget.
/// `VerseWidget.swift` repeats these colors. Change both together.
class VerseCardTheme {
  const VerseCardTheme({
    required this.id,
    required this.name,
    required this.meaning,
    required this.top,
    required this.bottom,
    required this.ink,
    required this.accent,
  });

  final String id;
  final String name;

  /// What the color stands for, shown under the color choices.
  final String meaning;
  final Color top;
  final Color bottom;
  final Color ink;
  final Color accent;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, bottom],
  );
}

/// The colors that churches use through the year, plus sky blue and sand.
/// Dark and light take turns, so neighboring cards contrast.
const verseCardThemes = <VerseCardTheme>[
  VerseCardTheme(
    id: 'purple',
    name: 'Violet',
    meaning: 'Advent and Lent',
    top: Color(0xFF553486),
    bottom: Color(0xFF3A2168),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFEBDCA8),
  ),
  VerseCardTheme(
    id: 'gold',
    name: 'Gold',
    meaning: 'Christmas and Easter',
    top: Color(0xFFF4D680),
    bottom: Color(0xFFE2B44F),
    ink: Color(0xFF2B1D04),
    accent: Color(0xFF4A3002),
  ),
  VerseCardTheme(
    id: 'blue',
    name: 'Marian blue',
    meaning: 'the Virgin Mary',
    top: Color(0xFF2A5298),
    bottom: Color(0xFF17356E),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFD3E3FF),
  ),
  VerseCardTheme(
    id: 'white',
    name: 'White',
    meaning: 'joy and the Resurrection',
    top: Color(0xFFFFFFFF),
    bottom: Color(0xFFF7F1E4),
    ink: Color(0xFF1D1D1F),
    accent: Color(0xFF6E4E08),
  ),
  VerseCardTheme(
    id: 'crimson',
    name: 'Crimson',
    meaning: 'Pentecost and the martyrs',
    top: Color(0xFFA3283B),
    bottom: Color(0xFF741526),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFFFDDC8),
  ),
  VerseCardTheme(
    id: 'sky',
    name: 'Sky',
    meaning: 'the angels',
    top: Color(0xFFD3E6F7),
    bottom: Color(0xFFADCEEA),
    ink: Color(0xFF10263D),
    accent: Color(0xFF173D61),
  ),
  VerseCardTheme(
    id: 'green',
    name: 'Green',
    meaning: 'the weeks between the great seasons',
    top: Color(0xFF235C43),
    bottom: Color(0xFF174434),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFF0E2AE),
  ),
  VerseCardTheme(
    id: 'rose',
    name: 'Rose',
    meaning: 'the Sundays of joy in Advent and Lent',
    top: Color(0xFFF6DADA),
    bottom: Color(0xFFE8BABC),
    ink: Color(0xFF3A1418),
    accent: Color(0xFF6B1F28),
  ),
  VerseCardTheme(
    id: 'midnight',
    name: 'Black',
    meaning: 'mourning and remembrance',
    top: Color(0xFF262833),
    bottom: Color(0xFF0D0E14),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFE5C476),
  ),
  VerseCardTheme(
    id: 'sand',
    name: 'Sand',
    meaning: 'the desert and the Holy Land',
    top: Color(0xFFECE0CB),
    bottom: Color(0xFFD9C6A6),
    ink: Color(0xFF2E2212),
    accent: Color(0xFF573A10),
  ),
];

/// A set of colors that the cards take turns with.
class CardPalette {
  const CardPalette(this.id, this.name, this.themeIds);
  final String id;
  final String name;
  final List<String> themeIds;
}

/// `VerseWidget.swift` repeats these sets. Change both together.
const cardPalettes = <CardPalette>[
  CardPalette('mixed', 'Church year', [
    'purple',
    'gold',
    'blue',
    'white',
    'crimson',
    'sky',
    'green',
    'rose',
    'midnight',
    'sand',
  ]),
  CardPalette('glass', 'Stained glass', [
    'blue',
    'crimson',
    'gold',
    'green',
    'purple',
  ]),
  CardPalette('easter', 'Easter morning', [
    'white',
    'gold',
    'sky',
    'rose',
    'sand',
  ]),
  CardPalette('cathedral', 'Cathedral', [
    'midnight',
    'gold',
    'purple',
    'sand',
    'crimson',
  ]),
];

VerseCardTheme verseCardTheme(String id) =>
    verseCardThemes.firstWhere((t) => t.id == id);

/// Whether [choice] names a palette or a single color.
bool isColorChoice(String? choice) =>
    cardPalettes.any((p) => p.id == choice) ||
    verseCardThemes.any((t) => t.id == choice);

/// The color of the verse at [position] among the cards being shown.
/// `VerseWidget.swift` has the same rule. Change both together.
VerseCardTheme themeAt(String choice, int position) {
  for (final palette in cardPalettes) {
    if (palette.id != choice) continue;
    return verseCardTheme(palette.themeIds[position % palette.themeIds.length]);
  }
  return verseCardTheme(choice);
}

/// The simple shapes behind the cards and on the wallpapers.
enum Motif {
  arches('Arches'),
  halo('Halo'),
  cross('Cross');

  const Motif(this.label);
  final String label;
}

/// Draws a [Motif] in soft tones of one color.
class MotifPainter extends CustomPainter {
  const MotifPainter({
    required this.motif,
    required this.color,
    this.opacity = .055,
  });

  final Motif motif;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..color = color.withValues(alpha: opacity);
    switch (motif) {
      case Motif.arches:
        for (final scale in const [1.0, .74, .48, .22]) {
          final width = size.width * .92 * scale;
          final height = width * .5 + size.width * .42 * scale;
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(
                (size.width - width) / 2,
                size.height - height,
                width,
                height,
              ),
              topLeft: Radius.circular(width / 2),
              topRight: Radius.circular(width / 2),
            ),
            fill,
          );
        }
      case Motif.halo:
        final center = Offset(size.width * .78, size.height * .84);
        for (final radius in const [.86, .64, .42, .2]) {
          canvas.drawCircle(center, size.width * radius, fill);
        }
      case Motif.cross:
        final x = size.width / 2;
        final top = size.height - size.width * .9;
        final arm = size.width * .1;
        final beam = top + size.width * .26;
        final corner = Radius.circular(size.width * .035);
        RRect bar(double left, double top, double right, double bottom) =>
            RRect.fromLTRBR(left, top, right, bottom, corner);
        // One path, so the crossing is not drawn twice.
        canvas.drawPath(
          Path.combine(
            PathOperation.union,
            Path()..addRRect(
              bar(x - arm, top, x + arm, size.height + size.width * .1),
            ),
            Path()..addRRect(
              bar(size.width * .18, beam, size.width * .82, beam + arm * 2),
            ),
          ),
          Paint()..color = color.withValues(alpha: opacity * 1.5),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MotifPainter old) =>
      old.motif != motif || old.color != color || old.opacity != opacity;
}

/// The larger, quieter version of the shapes on the panel above a verse.
class PanelPainter extends CustomPainter {
  const PanelPainter({required this.motif, required this.color});
  final Motif motif;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color.withValues(alpha: .075);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // Drawn for 400 by 360 points, then grown to cover the panel.
    final scale = math.max(size.width / 400, size.height / 360);
    canvas.translate(
      (size.width - 400 * scale) / 2,
      (size.height - 360 * scale) / 2,
    );
    canvas.scale(scale);
    switch (motif) {
      case Motif.arches:
        for (final radius in const [150.0, 108.0, 66.0]) {
          canvas.drawRRect(
            RRect.fromLTRBAndCorners(
              200 - radius,
              330 - radius * 1.6,
              200 + radius,
              400,
              topLeft: Radius.circular(radius),
              topRight: Radius.circular(radius),
            ),
            fill,
          );
        }
      case Motif.halo:
        for (final radius in const [190.0, 135.0, 80.0]) {
          canvas.drawCircle(const Offset(330, 60), radius, fill);
        }
      case Motif.cross:
        // One path, so the crossing is not drawn twice.
        canvas.drawPath(
          Path.combine(
            PathOperation.union,
            Path()..addRect(const Rect.fromLTWH(286, 60, 34, 308)),
            Path()..addRect(const Rect.fromLTWH(214, 144, 178, 34)),
          ),
          fill,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PanelPainter old) =>
      old.motif != motif || old.color != color;
}

/// The color of a card for small things on the page around it, where it is easy
/// to see there. Otherwise black or white.
Color easyOn(Color page, VerseCardTheme theme) {
  final ground = page.computeLuminance();
  return [theme.top, theme.bottom].firstWhere(
    (color) {
      final light = color.computeLuminance();
      return (math.max(light, ground) + .05) /
              (math.min(light, ground) + .05) >=
          4.5;
    },
    orElse: () =>
        ground > .5 ? const Color(0xFF1D1D1F) : const Color(0xFFFFFFFF),
  );
}
