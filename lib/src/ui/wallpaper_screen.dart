import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'card_theme.dart';
import 'modules.dart';
import 'unlock_screen.dart';

class WallpaperPainter extends CustomPainter {
  const WallpaperPainter({
    required this.theme,
    required this.motif,
    this.text,
    this.reference,
    this.fontFamily,
  });

  final VerseCardTheme theme;
  final Motif motif;
  final String? text;
  final String? reference;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = theme.gradient.createShader(all));
    MotifPainter(color: theme.ink, motif: motif).paint(canvas, size);
    final words = text;
    if (words == null) return;
    // The clock covers the top of the Lock Screen and the buttons cover the
    // bottom, so the verse sits a little below the middle.
    final unit = size.width / 100;
    final painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: words,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: unit * (words.length > 150 ? 5 : 6.2),
          height: 1.25,
          fontWeight: FontWeight.w700,
          letterSpacing: unit * -.1,
          color: theme.ink,
        ),
        children: [
          TextSpan(
            text: '\n\n$reference',
            style: TextStyle(
              fontSize: unit * 3.9,
              height: 1.1,
              letterSpacing: 0,
              color: theme.accent,
            ),
          ),
        ],
      ),
    )..layout(maxWidth: unit * 74);
    painter.paint(
      canvas,
      Offset(
        (size.width - painter.width) / 2,
        size.height * .57 - painter.height / 2,
      ),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(WallpaperPainter old) =>
      old.theme != theme ||
      old.motif != motif ||
      old.text != text ||
      old.reference != reference ||
      old.fontFamily != fontFamily;
}

/// Draws the wallpaper at the phone's full resolution.
Future<Uint8List> renderWallpaper(WallpaperPainter painter, Size pixels) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), pixels);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    pixels.width.round(),
    pixels.height.round(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Wallpapers are drawn by the app, so there are no picture rights to clear.
/// Everyone can try them out. Saving one is part of the full app.
class WallpaperScreen extends StatefulWidget {
  const WallpaperScreen({super.key});

  @override
  State<WallpaperScreen> createState() => _WallpaperScreenState();
}

class _WallpaperScreenState extends State<WallpaperScreen> {
  VerseCardTheme? _theme;
  Motif _motif = Motif.arches;
  bool _withVerse = true;
  bool _saving = false;

  Future<void> _save(WallpaperPainter painter) async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final view = View.of(context);
    try {
      final bytes = await renderWallpaper(painter, view.physicalSize);
      if (!await Gal.requestPermission()) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'To save wallpapers, allow photo access for this app in the '
              'iPhone Settings.',
            ),
          ),
        );
        return;
      }
      await Gal.putImageBytes(bytes, name: 'verse-wallpaper');
      if (mounted) await _showSteps();
    } on GalException {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('The wallpaper could not be saved. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSteps() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const WallpaperSteps(),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final verse = state.dailyVerse;
    final theme = _theme ?? state.theme;
    final screen = MediaQuery.sizeOf(context);
    final painter = WallpaperPainter(
      theme: theme,
      motif: _motif,
      text: _withVerse ? state.textOf(verse).text : null,
      reference: verse.reference,
      fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
    );
    return AppPage(
      title: 'Wallpapers',
      footer: FilledButton(
        onPressed: _saving
            ? null
            : state.access.isOpen
            ? () => _save(painter)
            : () => openScreen(
                context,
                const UnlockScreen(
                  headline: 'Saving wallpapers is in the full app',
                ),
              ),
        child: Text(_saving ? 'Saving…' : 'Save to Photos'),
      ),
      children: [
        Center(
          child: SizedBox(
            height: screen.height * .4,
            child: AspectRatio(
              aspectRatio: screen.aspectRatio,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: CustomPaint(painter: painter),
              ),
            ),
          ),
        ),
        Tile(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pills(
                options: {for (final m in Motif.values) m: m.label},
                chosen: _motif,
                onChosen: (m) => setState(() => _motif = m),
              ),
              const SizedBox(height: 14),
              ColorPicker(
                chosen: theme.id,
                onChosen: (id) => setState(() => _theme = verseCardTheme(id)),
              ),
            ],
          ),
        ),
        Tile(
          padding: EdgeInsets.zero,
          child: SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            title: Text(
              "Include today's verse",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            value: _withVerse,
            onChanged: (v) => setState(() => _withVerse = v),
          ),
        ),
      ],
    );
  }
}

/// iPhone does not let an app set the wallpaper, so this shows the person how.
class WallpaperSteps extends StatelessWidget {
  const WallpaperSteps({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Saved to your photos', style: text.titleLarge),
            const SizedBox(height: 6),
            Text('To use it as your wallpaper:', style: text.bodyLarge),
            const SizedBox(height: 12),
            for (final (i, step) in const [
              'Open the iPhone Settings and tap Wallpaper.',
              'Tap Add New Wallpaper, then Photos.',
              'Choose the saved picture and tap Add.',
              'Pick the Lock Screen, the Home Screen or both.',
            ].indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${i + 1}. $step', style: text.bodyLarge),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
