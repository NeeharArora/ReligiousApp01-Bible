import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/bible.dart';
import '../data/content.dart';
import 'card_theme.dart';

/// One card. Tapping turns it over to show the explanation on the back.
class VerseCard extends StatefulWidget {
  const VerseCard({
    super.key,
    required this.verse,
    required this.text,
    required this.source,
    required this.theme,
  });

  final Verse verse;
  final String text;
  final BibleInfo source;
  final VerseCardTheme theme;

  @override
  State<VerseCard> createState() => _VerseCardState();
}

class _VerseCardState extends State<VerseCard>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _flip() {
    final toBack =
        _turn.status == AnimationStatus.dismissed ||
        _turn.status == AnimationStatus.reverse;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = toBack ? 1 : 0;
    } else {
      toBack ? _turn.forward() : _turn.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _flip,
      child: AnimatedBuilder(
        animation: _turn,
        builder: (context, _) {
          final angle = Curves.easeInOut.transform(_turn.value) * math.pi;
          final showBack = angle > math.pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0011)
              ..rotateY(showBack ? angle - math.pi : angle),
            child: showBack
                ? _Back(
                    verse: widget.verse,
                    source: widget.source,
                    theme: widget.theme,
                  )
                : _Front(
                    verse: widget.verse,
                    text: widget.text,
                    source: widget.source,
                    theme: widget.theme,
                  ),
          );
        },
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.theme, required this.child, this.opacity = .22});
  final VerseCardTheme theme;
  final Widget child;
  final double opacity;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: theme.gradient,
      borderRadius: BorderRadius.circular(28),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: CustomPaint(
        painter: OrnamentPainter(color: theme.accent, opacity: opacity),
        child: child,
      ),
    ),
  );
}

class _Front extends StatelessWidget {
  const _Front({
    required this.verse,
    required this.text,
    required this.source,
    required this.theme,
  });
  final Verse verse;
  final String text;
  final BibleInfo source;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) {
    final size = switch (text.length) {
      < 90 => 32.0,
      < 150 => 28.0,
      < 185 => 25.0,
      _ => 22.0,
    };
    return _Shell(
      theme: theme,
      opacity: .4,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.fromLTRB(
            40,
            math.min(box.maxWidth * .42, box.maxHeight * .27),
            40,
            32,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(
                0,
                box.maxHeight -
                    math.min(box.maxWidth * .42, box.maxHeight * .27) -
                    32,
              ),
            ),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'EBGaramond',
                          fontSize: size,
                          height: 1.28,
                          color: theme.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    verse.reference,
                    style: TextStyle(
                      fontFamily: 'EBGaramond',
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                      color: theme.accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    source.name,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.ink.withValues(alpha: .8),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Tap for the explanation',
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.ink.withValues(alpha: .8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.verse, required this.source, required this.theme});
  final Verse verse;
  final BibleInfo source;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      fontFamily: 'EBGaramond',
      fontSize: 19,
      height: 1.38,
      color: theme.ink,
    );
    final small = TextStyle(
      fontSize: 12.5,
      height: 1.35,
      color: theme.ink.withValues(alpha: .8),
    );
    final heading = TextStyle(
      fontFamily: 'EBGaramond',
      fontSize: 21,
      fontWeight: FontWeight.w600,
      color: theme.accent,
    );
    final study = verse.study;
    return _Shell(
      theme: theme,
      opacity: 0,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 30),
        children: [
          Text(verse.reference, style: heading.copyWith(fontSize: 25)),
          const SizedBox(height: 12),
          Text(verse.note, style: body),
          const SizedBox(height: 10),
          Text("Based on Matthew Henry's Concise Commentary", style: small),
          if (study != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Divider(color: theme.accent.withValues(alpha: .5)),
            ),
            Text('Study note on ${study.title}', style: heading),
            const SizedBox(height: 8),
            Text(study.text, style: body.copyWith(fontSize: 18)),
            const SizedBox(height: 10),
            Text(studyNoteCredit, style: small),
          ],
        ],
      ),
    );
  }
}

/// The credit that the CC BY-SA 4.0 license asks for. Keep it with the notes.
const studyNoteCredit =
    'Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale '
    'Open Study Notes © 2023 Tyndale House Publishers. License: CC BY-SA 4.0.';
