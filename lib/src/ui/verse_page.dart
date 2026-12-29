import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/books.dart';
import '../data/content.dart';
import 'bible_screen.dart';
import 'card_theme.dart';
import 'coffee_screen.dart';
import 'edge_swipe.dart';
import 'fit_text.dart';
import 'modules.dart';
import 'study_note.dart';
import 'swipe_arrow.dart';

const _seam = 34.0, _touch = 44.0;

/// One verse, filling the screen: the verse on a panel of color, below it what
/// it means, and at the bottom the way into the Bible.
class VersePage extends StatelessWidget {
  const VersePage({
    super.key,
    required this.verse,
    this.topic = allTopics,
    this.arrow,
    this.prefersTall = false,
    this.onNext,
    this.onPrevious,
  });

  final Verse verse;

  /// The tab that shows this page. The colors take turns within it.
  final String topic;

  /// Makes the sign that there is more to swipe to, between the text and the
  /// bar. It is tall if [prefersTall] and the text leaves the room.
  final Widget Function(bool isTall)? arrow;
  final bool prefersTall;

  /// Turn the page. Offered as actions to people who use VoiceOver.
  final VoidCallback? onNext, onPrevious;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final shown = state.textOf(verse);
    final (:theme, :motif) = state.lookOf(verse, topic: topic);
    final isShort = MediaQuery.sizeOf(context).height <= 690;
    final ground = Theme.of(context).colorScheme.surface;
    return LayoutBuilder(
      builder: (context, box) {
        final panel = (box.maxHeight * (isShort ? .38 : .44)).roundToDouble();
        return ColoredBox(
          color: ground,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: panel,
                    child: _Panel(
                      text: shown.text,
                      theme: theme,
                      motif: motif,
                      onNext: onNext,
                      onPrevious: onPrevious,
                    ),
                  ),
                  Expanded(
                    child: _Meaning(
                      verse: verse,
                      accent: easyOn(ground, theme),
                      source: shown.source.name,
                      arrow: arrow,
                      prefersTall: prefersTall,
                    ),
                  ),
                  _ReadMore(verse: verse, theme: theme),
                ],
              ),
              Positioned(
                left: 0,
                top: panel - _seam,
                child: _SeamTab(verse.label),
              ),
              // Taller than the seam, so that the buttons are easy to hit.
              Positioned(
                right: 0,
                top: panel - _seam,
                child: Container(
                  width: _touch * 2 + 14,
                  height: _seam,
                  decoration: BoxDecoration(
                    color: ground,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(14),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: panel - _seam / 2 - _touch / 2,
                child: _Buttons(
                  verse: verse,
                  text: shown.text,
                  source: shown.source.name,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The verse itself, as large as fits.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.text,
    required this.theme,
    required this.motif,
    required this.onNext,
    required this.onPrevious,
  });
  final String text;
  final VerseCardTheme theme;
  final Motif motif;
  final VoidCallback? onNext, onPrevious;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(switch (text.length) {
      < 70 => 30.0,
      < 115 => 26.0,
      < 165 => 22.5,
      _ => 19.5,
    });
    final style = shownStyle(
      context,
      TextStyle(
        fontSize: size,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: size * -.015,
        color: theme.ink,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(gradient: theme.gradient),
      child: CustomPaint(
        painter: PanelPainter(motif: motif, color: theme.ink),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, _seam + 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: LayoutBuilder(
              builder: (context, box) => Semantics(
                container: true,
                customSemanticsActions: {
                  const CustomSemanticsAction(label: 'Next verse'): ?onNext,
                  const CustomSemanticsAction(label: 'Previous verse'):
                      ?onPrevious,
                },
                child: Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: sized(
                    style,
                    fittingSize(text, style, box.biggest, 9) ?? 9,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The topic, cut into the lower edge of the panel.
class _SeamTab extends StatelessWidget {
  const _SeamTab(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: _seam,
      padding: const EdgeInsets.fromLTRB(22, 0, 14, 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.only(topRight: Radius.circular(14)),
      ),
      child: Text(
        label,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
        style: TextStyle(
          fontSize: 13,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({
    required this.verse,
    required this.text,
    required this.source,
  });
  final Verse verse;
  final String text;
  final String source;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final isSaved = state.isSaved(verse.id);
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          fixedSize: const Size.square(_touch),
          minimumSize: const Size.square(_touch),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: isSaved ? 'Remove from saved' : 'Save verse',
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: 26,
            ),
            onPressed: () {
              state.toggleSaved(verse.id);
              say(
                context,
                isSaved
                    ? 'Removed from your saved verses.'
                    : 'Saved. Find it in the menu.',
                above: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.6)
                    .scale(58),
                pages: Scrollable.maybeOf(context, axis: Axis.vertical),
              );
            },
          ),
          Builder(
            builder: (button) => IconButton(
              tooltip: 'Share verse',
              icon: const Icon(Icons.ios_share_rounded, size: 24),
              onPressed: () => _share(button),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _share(BuildContext button) {
    // An iPad points the share sheet at the button.
    final box = button.findRenderObject()! as RenderBox;
    return SharePlus.instance.share(
      ShareParams(
        text: '$text\n\n${verse.reference}, $source',
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }
}

/// The reference, what the verse means and which Bible it comes from.
class _Meaning extends StatelessWidget {
  const _Meaning({
    required this.verse,
    required this.accent,
    required this.source,
    required this.arrow,
    required this.prefersTall,
  });
  final Verse verse;
  final Color accent;
  final String source;
  final Widget Function(bool isTall)? arrow;
  final bool prefersTall;

  static const _study = 'Study note';
  static const _top = 8.0, _side = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    // Beyond this, long words would no longer fit on a line.
    final body = scaler.clamp(maxScaleFactor: 2.4);
    final calm = scaler.clamp(maxScaleFactor: 1.6);
    final title = shownStyle(
      context,
      TextStyle(
        fontSize: calm.scale(21),
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
        color: colors.onSurface,
      ),
    );
    final base = (MediaQuery.sizeOf(context).height * .0202).clamp(14.5, 17.0);
    final note = shownStyle(
      context,
      TextStyle(
        fontSize: body.scale(base),
        height: 1.5,
        letterSpacing: -.1,
        color: colors.onSurface,
      ),
    );
    final small = shownStyle(
      context,
      TextStyle(
        fontSize: calm.scale(13),
        height: 1.4,
        letterSpacing: 0,
        color: colors.onSurfaceVariant,
      ),
    );
    final about = small.copyWith(fontWeight: FontWeight.w600, color: accent);
    final passage = switch (verse.passage) {
      (final first, final last) when first == last => 'About verse $first',
      (final first, final last) => 'About verses $first to $last',
      null => null,
    };
    const basis = "Based on Matthew Henry's Concise Commentary";
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - _side * 2;
        final link = verse.study == null
            ? 0.0
            : 14 +
                  _measure(
                    _study,
                    small.copyWith(fontWeight: FontWeight.w600),
                  ).width;
        final credits =
            _measure(basis, small, width).height +
            _measure(source, small, width - link).height;
        final others =
            _measure(verse.reference, title, width).height +
            (passage == null ? 0 : _measure(passage, about, width).height + 2) +
            math.max(credits, link == 0 ? 0 : _touch) +
            (_top + 5 + 9 + (arrow == null ? 10 : 4));
        final room = box.maxHeight - others;
        double? fit(double room) => room <= 0
            ? null
            : fittingSize(verse.note, note, Size(width, room), body.scale(13));
        final tall = prefersTall
            ? fit(room - SwipeArrow.tallHeight(context))
            : null;
        final isTall = tall != null && tall >= body.scale(13.5);
        final size = isTall
            ? tall
            : fit(arrow == null ? room : room - SwipeArrow.lowHeight);
        final words = Padding(
          padding: const EdgeInsets.fromLTRB(_side, _top, _side, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: _Plain(verse.reference, title)),
              if (passage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _Plain(passage, about),
                ),
              const SizedBox(height: 5),
              _Plain(verse.note, sized(note, size ?? note.fontSize!)),
              const SizedBox(height: 9),
              if (verse.study case final study?)
                _WithLink(
                  label: _study,
                  style: small.copyWith(fontWeight: FontWeight.w600),
                  onTap: () => showStudyNote(context, study),
                  above: _Plain(basis, small),
                  beside: _Plain(source, small),
                  room: link,
                )
              else
                _Plain('$basis\n$source', small),
            ],
          ),
        );
        // Text that does not fit scrolls. A swipe past its end turns the page.
        final text = size == null
            ? EdgeSwipe(
                child: _FadingEnd(
                  color: colors.surface,
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.only(bottom: 24),
                    child: words,
                  ),
                ),
              )
            : ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: words,
                ),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: text),
            ?arrow?.call(isTall),
          ],
        );
      },
    );
  }

  static Size _measure(
    String text,
    TextStyle style, [
    double width = double.infinity,
  ]) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    final size = painter.size;
    painter.dispose();
    return size;
  }
}

/// Text whose size has been worked out already.
class _Plain extends StatelessWidget {
  const _Plain(this.text, this.style);
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: style, textScaler: TextScaler.noScaling);
}

/// Two lines with a quiet link at the end of the second. The link reaches up
/// over the first line, so that it is easy to hit without taking more space.
class _WithLink extends StatelessWidget {
  const _WithLink({
    required this.label,
    required this.style,
    required this.onTap,
    required this.above,
    required this.beside,
    required this.room,
  });
  final String label;
  final TextStyle style;
  final VoidCallback onTap;
  final Widget above, beside;

  /// How wide the link is, with the gap before it.
  final double room;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _touch),
    child: Stack(
      alignment: Alignment.bottomLeft,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            above,
            Padding(
              padding: EdgeInsets.only(right: room),
              child: beside,
            ),
          ],
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(_touch, _touch),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.bottomRight,
              splashFactory: NoSplash.splashFactory,
              overlayColor: Colors.transparent,
              textStyle: style,
            ),
            onPressed: onTap,
            child: Text(label, textScaler: TextScaler.noScaling),
          ),
        ),
      ],
    ),
  );
}

/// Softens the lower edge, to show that the text goes on.
class _FadingEnd extends StatelessWidget {
  const _FadingEnd({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: 28,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: 0), color],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The bar at the bottom: it opens the chapter with the verse marked, and the
/// button at its right end opens the coffee.
class _ReadMore extends StatelessWidget {
  const _ReadMore({required this.verse, required this.theme});
  final Verse verse;
  final VerseCardTheme theme;

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context)
        .placeInBible(VersePlace(verse.book, verse.chapter, verse.number));
    TextStyle style(double size, FontWeight weight) => TextStyle(
      fontSize: size,
      height: 1.25,
      fontWeight: weight,
      letterSpacing: -.1,
      color: theme.ink,
    );
    final chapter = Text(
      '${chapterName(place.book, place.chapter)} in the Bible',
      style: style(15, FontWeight.w600),
    );
    final below = MediaQuery.paddingOf(context).bottom;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [theme.top, theme.bottom]),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => openScreen(
                        context,
                        BibleScreen(
                          book: place.book,
                          chapter: place.chapter,
                          verse: place.verse,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(22, 10, 10, 10 + below),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tap to read more',
                              style: style(13, FontWeight.w400),
                            ),
                            const SizedBox(height: 2),
                            // Long names shrink a little; large text wraps.
                            if (MediaQuery.textScalerOf(context).scale(1) > 1.2)
                              chapter
                            else
                              FittedBox(fit: BoxFit.scaleDown, child: chapter),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(0, 6, 14, 6 + below),
                  child: const Center(widthFactor: 1, child: CoffeeButton()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
