import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'card_theme.dart';
import 'modules.dart';
import 'widget_interval_screen.dart';

/// iPhone does not let an app add its own widget, so this shows the person how.
class WidgetGuideScreen extends StatelessWidget {
  const WidgetGuideScreen({super.key});

  static const _add = [
    (
      'Touch and hold an empty part of your Home Screen',
      'Keep holding until the apps start to move.',
    ),
    (
      'Tap Edit in the top corner',
      'Then tap Add Widget. On iOS 17 there is no Edit: tap the + button.',
    ),
    (
      'Search for Daily Bible',
      'Tap Daily Bible 4u. Swipe to see the small, medium and large sizes, '
          'then tap Add Widget.',
    ),
    ('Tap Done', 'Drag the widget first if you want it somewhere else.'),
  ];

  static const _lock = [
    (
      'Touch and hold your Lock Screen',
      'Unlock it with Face ID first, but stay on that screen.',
    ),
    ('Tap Customize', 'If iPhone asks which screen, choose the Lock Screen.'),
    (
      'Tap Add Widgets',
      'The box is below the clock or near the bottom. If it is full, '
          'remove a widget first. '
          'Then choose Daily Bible 4u in the list.',
    ),
    (
      'Tap the verse or the small circle',
      'Close the list, then tap Done. To put the verse reference above the clock instead, '
          'tap the date.',
    ),
  ];

  static const _change = [
    ('Touch and hold the widget', 'A short menu opens.'),
    (
      'Tap Edit Widget',
      'Choose the Bible, topic and color, or a time of its own for a new '
          'verse.',
    ),
    ('Tap outside the widget', 'Your choices are saved.'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = AppScope.of(context);
    final theme = state.theme;
    final about = state.access.isOpen
        ? 'You can add more than one widget and give each its own topic.'
        : 'The widget goes through your free verses. Choosing a topic, and all '
              '300 verses, is in Premium.';
    Widget steps(String title, List<(String, String)> steps, int first) => Tile(
      title: title,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
      child: Column(
        children: [
          for (final (i, step) in steps.indexed)
            _Step(
              number: i + 1,
              step: step,
              picture: _Picture(first + i, theme),
            ),
        ],
      ),
    );
    return AppPage(
      title: 'Verse widget',
      intro:
          'A Bible verse on your Home Screen, in the colors you choose, '
          'and on your Lock Screen.',
      children: [
        const WidgetIntervalTile(),
        steps('Add it to your Home Screen', _add, 0),
        steps(
          'Add it to your Lock Screen',
          _lock,
          _add.length + _change.length,
        ),
        const Tile(
          title: 'Not in the list?',
          padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Text(
            'Open this app once, then restart your iPhone and look again. '
            'A new app can take a few minutes to appear in the list.',
          ),
        ),
        steps('Change what it shows', _change, _add.length),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '$about '
            'If your Home Screen icons are tinted, iPhone replaces the widget '
            'colors with your tint. On the Lock Screen, iPhone always chooses '
            'the color.',
            style: text.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.step,
    required this.picture,
  });
  final int number;
  final (String, String) step;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: picture),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$number. ${step.$1}', style: text.titleMedium),
                const SizedBox(height: 4),
                Text(step.$2, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A simple drawing of a phone for each step.
class _Picture extends StatelessWidget {
  const _Picture(this.step, this.theme);
  final int step;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(84, 128),
    painter: _PhonePainter(step, theme, Theme.of(context).colorScheme),
  );
}

class _PhonePainter extends CustomPainter {
  const _PhonePainter(this.step, this.theme, this.colors);
  final int step;
  final VerseCardTheme theme;
  final ColorScheme colors;

  static const _widgetBox = Rect.fromLTWH(9, 18, 66, 34);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    RRect round(Rect r, double radius) =>
        RRect.fromRectAndRadius(r, Radius.circular(radius));
    void block(Rect r, double radius, Color color) =>
        canvas.drawRRect(round(r, radius), fill..color = color);

    block(Offset.zero & size, 13, colors.surfaceContainerHighest);
    canvas.drawRRect(
      round((Offset.zero & size).deflate(1), 12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colors.outline,
    );

    final apps = colors.outline.withValues(alpha: .38);
    void grid(int fromRow) {
      for (var row = fromRow; row < 5; row++) {
        for (var col = 0; col < 3; col++) {
          if (step == 0 && row == 4) continue;
          block(Rect.fromLTWH(11 + col * 22, 20 + row * 20, 16, 15), 4, apps);
        }
      }
    }

    void verseWidget(Rect r) {
      canvas.drawRRect(
        round(r, 7),
        Paint()..shader = theme.gradient.createShader(r),
      );
      for (final (i, w) in [.7, .55, .35].indexed) {
        final width = r.width * w;
        block(
          Rect.fromLTWH(
            r.center.dx - width / 2,
            r.top + r.height * (.26 + i * .2),
            width,
            3,
          ),
          1.5,
          i == 2 ? theme.accent : theme.ink,
        );
      }
    }

    void clock() {
      block(const Rect.fromLTWH(27, 14, 30, 3), 1.5, apps);
      block(const Rect.fromLTWH(17, 22, 50, 15), 5, colors.outline);
    }

    void touch(Offset at) {
      canvas.drawCircle(
        at,
        13,
        Paint()..color = colors.primary.withValues(alpha: .25),
      );
      canvas.drawCircle(at, 7, Paint()..color = colors.primary);
    }

    switch (step) {
      case 0:
        grid(0);
        touch(const Offset(42, 108));
      case 1:
        grid(1);
        block(const Rect.fromLTWH(9, 10, 26, 13), 6.5, colors.primary);
        block(const Rect.fromLTWH(15, 15, 14, 3), 1.5, colors.onPrimary);
        touch(const Offset(22, 32));
      case 2:
        block(const Rect.fromLTWH(9, 12, 66, 11), 5.5, apps);
        verseWidget(const Rect.fromLTWH(14, 34, 56, 48));
        block(const Rect.fromLTWH(14, 100, 56, 14), 7, colors.primary);
        block(const Rect.fromLTWH(27, 105.5, 30, 3), 1.5, colors.onPrimary);
      case 3:
        verseWidget(_widgetBox);
        grid(2);
        block(const Rect.fromLTWH(49, 5, 26, 10), 5, colors.primary);
      case 4:
        verseWidget(_widgetBox);
        grid(2);
        touch(const Offset(42, 46));
      case 5:
        verseWidget(_widgetBox);
        block(const Rect.fromLTWH(9, 58, 66, 58), 8, colors.surface);
        for (var i = 0; i < 4; i++) {
          block(Rect.fromLTWH(15, 66 + i * 12, 24, 3), 1.5, apps);
          block(Rect.fromLTWH(48, 66 + i * 12, 20, 3), 1.5, colors.primary);
        }
      case 6:
        verseWidget(_widgetBox);
        grid(2);
        touch(const Offset(42, 98));
      case 7:
        clock();
        touch(const Offset(42, 82));
      case 8:
        clock();
        block(const Rect.fromLTWH(20, 98, 44, 14), 7, colors.primary);
        block(const Rect.fromLTWH(29, 103.5, 26, 3), 1.5, colors.onPrimary);
      case 9:
        clock();
        canvas.drawRRect(
          round(const Rect.fromLTWH(12, 46, 60, 22), 6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = colors.primary,
        );
        block(const Rect.fromLTWH(38, 56, 8, 2), 1, colors.primary);
        block(const Rect.fromLTWH(41, 53, 2, 8), 1, colors.primary);
      default:
        clock();
        for (final (i, w) in [22.0, 36.0, 30.0].indexed) {
          block(Rect.fromLTWH(12, 48 + i * 7, w, 3), 1.5, colors.onSurface);
        }
        canvas.drawCircle(const Offset(63, 56), 9, fill..color = apps);
    }
  }

  @override
  bool shouldRepaint(_PhonePainter old) =>
      old.step != step || old.theme != theme || old.colors != colors;
}
