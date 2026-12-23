import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import 'verse_card.dart';

/// One verse card on a screen of its own.
class VerseScreen extends StatelessWidget {
  const VerseScreen({super.key, required this.verse});
  final Verse verse;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final shown = state.textOf(verse);
    final look = state.lookOf(verse);
    return Scaffold(
      appBar: AppBar(toolbarHeight: 48),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: VerseCard(
            verse: verse,
            text: shown.text,
            source: shown.source,
            theme: look.theme,
            motif: look.motif,
            isSaved: state.isSaved(verse.id),
            onSave: () => state.toggleSaved(verse.id),
          ),
        ),
      ),
    );
  }
}
