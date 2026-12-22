import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A color set for the cards, the wallpapers and the widget.
/// `VerseWidget.swift` repeats these colors. Change both together.
class VerseCardTheme {
  const VerseCardTheme({
    required this.id,
    required this.name,
    required this.top,
    required this.bottom,
    required this.ink,
    required this.accent,
  });

  final String id;
  final String name;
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

const verseCardThemes = <VerseCardTheme>[
  VerseCardTheme(
    id: 'purple',
    name: 'Royal purple',
    top: Color(0xFF4B2A7B),
    bottom: Color(0xFF24103F),
    ink: Color(0xFFFBF6EA),
    accent: Color(0xFFE3C278),
  ),
  VerseCardTheme(
    id: 'gold',
    name: 'Gold',
    top: Color(0xFFF0D48A),
    bottom: Color(0xFFC79A3B),
    ink: Color(0xFF2E1E05),
    accent: Color(0xFF5E3F08),
  ),
  VerseCardTheme(
    id: 'blue',
    name: 'Deep blue',
    top: Color(0xFF1F4480),
    bottom: Color(0xFF0B1B3A),
    ink: Color(0xFFF6F4EC),
    accent: Color(0xFFE0C077),
  ),
  VerseCardTheme(
    id: 'crimson',
    name: 'Crimson',
    top: Color(0xFF8E1B2C),
    bottom: Color(0xFF430A14),
    ink: Color(0xFFFCF3EA),
    accent: Color(0xFFEBC884),
  ),
  VerseCardTheme(
    id: 'white',
    name: 'White and gold',
    top: Color(0xFFFFFFFF),
    bottom: Color(0xFFF5ECD8),
    ink: Color(0xFF33270F),
    accent: Color(0xFF8A6414),
  ),
];

VerseCardTheme verseCardTheme(String? id) => verseCardThemes.firstWhere(
  (t) => t.id == id,
  orElse: () => verseCardThemes.first,
);

enum Ornament { window, rays }

/// Line art behind the text: a church window, or light falling from above.
class OrnamentPainter extends CustomPainter {
  const OrnamentPainter({
    required this.color,
    this.ornament = Ornament.window,
    this.opacity = .22,
  });

  final Color color;
  final Ornament ornament;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    switch (ornament) {
      case Ornament.window:
        _window(canvas, size);
      case Ornament.rays:
        _rays(canvas, size);
    }
  }

  void _window(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    final pen = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * .004;
    for (final inset in [.055, .08]) {
      final d = unit * inset;
      canvas.drawPath(_arch(Offset.zero & size, d), pen);
    }
    // The rose at the top of the window.
    final center = Offset(size.width / 2, unit * .27);
    final radius = unit * .13;
    canvas.drawCircle(center, radius, pen);
    canvas.drawCircle(center, radius * .28, pen);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final petal = center + Offset.fromDirection(angle, radius * .62);
      canvas.drawCircle(petal, radius * .3, pen);
    }
  }

  Path _arch(Rect rect, double inset) {
    final r = rect.deflate(inset);
    final spring = r.top + r.width * .5;
    return Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, spring)
      ..quadraticBezierTo(
        r.left + r.width * .04,
        r.top + r.width * .16,
        r.center.dx,
        r.top,
      )
      ..quadraticBezierTo(
        r.right - r.width * .04,
        r.top + r.width * .16,
        r.right,
        spring,
      )
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  void _rays(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, -size.height * .08);
    final reach = size.height * 1.2;
    const count = 11;
    const spread = math.pi * .62;
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < count; i++) {
      final a = math.pi / 2 - spread / 2 + spread * (i + .25) / count;
      final b = a + spread / count * .5;
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          origin.dx + math.cos(a) * reach,
          origin.dy + math.sin(a) * reach,
        )
        ..lineTo(
          origin.dx + math.cos(b) * reach,
          origin.dy + math.sin(b) * reach,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: opacity * 1.3),
              color.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(OrnamentPainter old) =>
      old.color != color || old.ornament != ornament || old.opacity != opacity;
}
