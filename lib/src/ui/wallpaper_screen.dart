import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'card_theme.dart';

/// Backgrounds drawn by the app, so there are no picture rights to clear.
class WallpaperScreen extends StatelessWidget {
  const WallpaperScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Wallpapers')),
    body: GridView.count(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      crossAxisCount: 2,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 9 / 17,
      children: [
        for (final theme in verseCardThemes)
          for (final ornament in Ornament.values)
            Semantics(
              button: true,
              label: '${theme.name}, ${_ornamentName(ornament)}',
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        WallpaperPreview(theme: theme, ornament: ornament),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    painter: WallpaperPainter(theme: theme, ornament: ornament),
                  ),
                ),
              ),
            ),
      ],
    ),
  );
}

String _ornamentName(Ornament o) => switch (o) {
  Ornament.window => 'church window',
  Ornament.rays => 'light rays',
};

class WallpaperPainter extends CustomPainter {
  const WallpaperPainter({
    required this.theme,
    required this.ornament,
    this.text,
    this.reference,
  });

  final VerseCardTheme theme;
  final Ornament ornament;
  final String? text;
  final String? reference;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = theme.gradient.createShader(all));
    OrnamentPainter(
      color: theme.accent,
      ornament: ornament,
      opacity: .3,
    ).paint(canvas, size);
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
          fontFamily: 'EBGaramond',
          fontSize: unit * (words.length > 150 ? 5.4 : 6.6),
          height: 1.3,
          color: theme.ink,
        ),
        children: [
          TextSpan(
            text: '\n\n$reference',
            style: TextStyle(
              fontSize: unit * 4.6,
              height: 1.1,
              fontWeight: FontWeight.w600,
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
      old.theme != theme || old.ornament != ornament || old.text != text;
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

class WallpaperPreview extends StatefulWidget {
  const WallpaperPreview({
    super.key,
    required this.theme,
    required this.ornament,
  });
  final VerseCardTheme theme;
  final Ornament ornament;

  @override
  State<WallpaperPreview> createState() => _WallpaperPreviewState();
}

class _WallpaperPreviewState extends State<WallpaperPreview> {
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
    final painter = WallpaperPainter(
      theme: widget.theme,
      ornament: widget.ornament,
      text: _withVerse ? state.textOf(verse).text : null,
      reference: verse.reference,
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.theme.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: AspectRatio(
                  aspectRatio: MediaQuery.sizeOf(context).aspectRatio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: CustomPaint(painter: painter),
                  ),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 28),
              title: const Text("Include today's verse"),
              value: _withVerse,
              onChanged: (v) => setState(() => _withVerse = v),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 20),
              child: FilledButton(
                onPressed: _saving ? null : () => _save(painter),
                child: Text(_saving ? 'Saving…' : 'Save to Photos'),
              ),
            ),
          ],
        ),
      ),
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
      child: Padding(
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
