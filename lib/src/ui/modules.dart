import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'card_theme.dart';

/// The building blocks that every screen is made from.

const _tileRadius = 20.0;

/// The bar on top of the verses, the same in light and dark mode.
const barColor = Color(0xFF141416);
const barQuiet = Color(0xFFB5B5BD);
const barGold = Color(0xFFF4D680);

/// Neutral grays, so that the verse cards bring the color.
ThemeData appTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final ink = light ? const Color(0xFF1D1D1F) : const Color(0xFFF5F5F7);
  final page = light ? const Color(0xFFFFFFFF) : const Color(0xFF141416);
  final tile = light ? const Color(0xFFF1F1F4) : const Color(0xFF242428);
  final quiet = light ? const Color(0xFF5F5F66) : const Color(0xFFA9A9B1);
  final line = light ? const Color(0xFFE3E3E8) : const Color(0xFF38383A);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF5B3A8E),
        brightness: brightness,
      ).copyWith(
        primary: ink,
        onPrimary: page,
        surface: page,
        onSurface: ink,
        onSurfaceVariant: quiet,
        surfaceContainerLow: tile,
        surfaceContainerHighest: light
            ? const Color(0xFFE6E6EB)
            : const Color(0xFF34343A),
        outline: quiet,
        outlineVariant: line,
      );
  final base = ThemeData(colorScheme: scheme);
  final text = base.textTheme;
  TextStyle? bold(TextStyle? s, double size, double spacing) => s?.copyWith(
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: spacing,
    height: 1.12,
    color: ink,
  );
  return base.copyWith(
    scaffoldBackgroundColor: page,
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: const Color(0xFF1D1D1F),
      contentTextStyle: text.bodyMedium?.copyWith(
        fontSize: 15,
        color: const Color(0xFFFFFFFF),
      ),
      actionTextColor: barGold,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: light
            ? BorderSide.none
            : const BorderSide(color: Color(0xFF4A4A50)),
      ),
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
    ),
    textTheme: text.copyWith(
      headlineMedium: bold(text.headlineMedium, 34, -.8),
      titleLarge: bold(text.titleLarge, 21, -.3),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -.2,
      ),
      bodyLarge: text.bodyLarge?.copyWith(
        fontSize: 17,
        height: 1.4,
        letterSpacing: -.2,
      ),
      bodyMedium: text.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.4,
        letterSpacing: -.1,
        color: quiet,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        textStyle: text.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

/// A short message near the bottom, [above] the bar that is there. Swipes that
/// begin on it move the [pages] behind it.
void say(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  double above = 0,
  ScrollableState? pages,
}) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(
    SnackBar(
      content: pages == null
          ? Text(message)
          : _SwipeThrough(pages: pages, child: Text(message)),
      padding: pages == null ? null : EdgeInsets.zero,
      action: action,
      // Otherwise a message with an action would stay until it is tapped.
      persist: false,
      margin: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        12 + above + MediaQuery.viewPaddingOf(context).bottom,
      ),
    ),
  );

/// Whether the person asked for less movement on the screen. The iPhone's own
/// switch is [MediaQueryData.reduceMotion].
bool wantsCalm(BuildContext context) =>
    MediaQuery.reduceMotionOf(context) ||
    MediaQuery.disableAnimationsOf(context);

void openScreen(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

class _SwipeThrough extends StatefulWidget {
  const _SwipeThrough({required this.pages, required this.child});
  final ScrollableState pages;
  final Widget child;

  @override
  State<_SwipeThrough> createState() => _SwipeThroughState();
}

class _SwipeThroughState extends State<_SwipeThrough> {
  Drag? _drag;

  @override
  void dispose() {
    _drag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragStart: (start) {
      if (!widget.pages.mounted) return;
      _drag = widget.pages.position.drag(start, () => _drag = null);
    },
    onVerticalDragUpdate: (move) => _drag?.update(move),
    onVerticalDragEnd: (end) => _drag?.end(end),
    onVerticalDragCancel: () => _drag?.cancel(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: widget.child,
    ),
  );
}

/// A screen with a large title, a column of tiles and an optional footer.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.intro,
    required this.children,
    this.footer,
    this.showBack = true,
  });

  final String title;
  final String? intro;
  final List<Widget> children;
  final Widget? footer;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: showBack ? AppBar(toolbarHeight: 48) : null,
      body: SafeArea(
        // Without a footer the page scrolls on under the home indicator.
        bottom: footer != null,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  showBack ? 4 : 40,
                  20,
                  28 +
                      (footer == null
                          ? MediaQuery.paddingOf(context).bottom
                          : 0),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(title, style: text.headlineMedium),
                  ),
                  if (intro case final intro?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                      child: Text(
                        intro,
                        style: text.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: child,
                    ),
                ],
              ),
            ),
            if (footer case final footer?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(width: double.infinity, child: footer),
              ),
          ],
        ),
      ),
    );
  }
}

/// One rounded block.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    this.title,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    required this.child,
  });

  final String? title;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(_tileRadius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: title == null
          ? Padding(padding: padding, child: child)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Padding(padding: padding, child: child),
              ],
            ),
    ),
  );
}

/// A small tile that opens another screen.
class LinkTile extends StatelessWidget {
  const LinkTile({
    super.key,
    required this.icon,
    required this.label,
    this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: Tile(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.titleMedium),
                  if (detail case final detail?)
                    Text(detail, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of pills to choose one thing from.
class Pills<T> extends StatelessWidget {
  const Pills({
    super.key,
    required this.options,
    required this.chosen,
    required this.onChosen,
    this.padding = EdgeInsets.zero,
  });

  final Map<T, String> options;
  final T chosen;
  final ValueChanged<T> onChosen;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final MapEntry(:key, :value) in options.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: key == chosen,
                child: Material(
                  color: key == chosen
                      ? colors.primary
                      : colors.surfaceContainerHighest,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChosen(key),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            value,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: key == chosen
                                  ? colors.onPrimary
                                  : colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Round samples of the single colors.
class ColorPicker extends StatelessWidget {
  const ColorPicker({super.key, required this.chosen, required this.onChosen});

  final String chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in verseCardThemes)
          Semantics(
            button: true,
            selected: t.id == chosen,
            label: t.name,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChosen(t.id),
              child: Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2.5,
                    color: t.id == chosen
                        ? colors.primary
                        : const Color(0x00000000),
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: t.gradient,
                    border: Border.all(color: colors.outlineVariant),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The palettes, each shown as a strip of its colors.
class PalettePicker extends StatelessWidget {
  const PalettePicker({
    super.key,
    required this.chosen,
    required this.onChosen,
  });

  final String chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final p in cardPalettes)
          Semantics(
            button: true,
            selected: p.id == chosen,
            child: InkWell(
              onTap: () => onChosen(p.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 26,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: colors.outlineVariant),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final id in p.themeIds)
                                  Expanded(
                                    child: ColoredBox(
                                      color: verseCardTheme(id).top,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(
                      p.id == chosen
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: p.id == chosen ? colors.primary : colors.outline,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
