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
    required this.motif,
    this.isSaved = false,
    this.onSave,
  });

  final Verse verse;
  final String text;
  final BibleInfo source;
  final VerseCardTheme theme;
  final Motif motif;
  final bool isSaved;

  /// Saves the verse or removes it. Without it the card has no save button.
  final VoidCallback? onSave;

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
                ? _Back(verse: widget.verse, theme: widget.theme)
                : _Front(
                    verse: widget.verse,
                    text: widget.text,
                    source: widget.source,
                    theme: widget.theme,
                    motif: widget.motif,
                    isSaved: widget.isSaved,
                    onSave: widget.onSave,
                  ),
          );
        },
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.theme, this.motif, required this.child});
  final VerseCardTheme theme;
  final Motif? motif;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: theme.gradient,
      borderRadius: BorderRadius.circular(30),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F000000),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: CustomPaint(
        painter: motif == null
            ? null
            : MotifPainter(motif: motif!, color: theme.ink),
        child: child,
      ),
    ),
  );
}

/// The round button in the card's corner. The whole card takes the tap.
class _Corner extends StatelessWidget {
  const _Corner({required this.icon, required this.label, required this.theme});
  final IconData icon;
  final String label;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(shape: BoxShape.circle, color: theme.ink),
      child: Icon(icon, size: 24, color: theme.bottom),
    ),
  );
}

class _Front extends StatelessWidget {
  const _Front({
    required this.verse,
    required this.text,
    required this.source,
    required this.theme,
    required this.motif,
    required this.isSaved,
    required this.onSave,
  });
  final Verse verse;
  final String text;
  final BibleInfo source;
  final VerseCardTheme theme;
  final Motif motif;
  final bool isSaved;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final size = switch (text.length) {
      < 90 => 34.0,
      < 150 => 29.0,
      < 200 => 25.0,
      _ => 22.0,
    };
    const inset = 28.0;
    return _Shell(
      theme: theme,
      motif: motif,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.all(inset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, box.maxHeight - inset * 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topics[verse.topic]!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: theme.accent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      text,
                      style: TextStyle(
                        fontSize: size,
                        height: 1.18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: size * -.018,
                        color: theme.ink,
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            verse.reference,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.2,
                              color: theme.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            source.name,
                            style: TextStyle(fontSize: 14, color: theme.accent),
                          ),
                        ],
                      ),
                    ),
                    if (onSave case final onSave?)
                      IconButton(
                        tooltip: isSaved ? 'Remove from saved' : 'Save verse',
                        onPressed: onSave,
                        color: theme.ink,
                        icon: Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 28,
                        ),
                      ),
                    const SizedBox(width: 6),
                    _Corner(
                      icon: Icons.add_rounded,
                      label: 'Show the explanation',
                      theme: theme,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.verse, required this.theme});
  final Verse verse;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      fontSize: 17,
      height: 1.47,
      letterSpacing: -.2,
      color: theme.ink,
    );
    final small = TextStyle(fontSize: 13, height: 1.35, color: theme.accent);
    final heading = TextStyle(
      fontSize: 24,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
      color: theme.ink,
    );
    final study = verse.study;
    return _Shell(
      theme: theme,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.all(28),
        children: [
          Row(
            children: [
              Expanded(child: Text(verse.reference, style: heading)),
              const SizedBox(width: 12),
              _Corner(
                icon: Icons.close_rounded,
                label: 'Back to the verse',
                theme: theme,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(verse.note, style: body),
          const SizedBox(height: 12),
          Text("Based on Matthew Henry's Concise Commentary", style: small),
          if (study != null) ...[
            const SizedBox(height: 32),
            Text(
              'Study note on ${study.title}',
              style: heading.copyWith(fontSize: 19),
            ),
            const SizedBox(height: 10),
            Text(study.text, style: body),
            const SizedBox(height: 12),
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
