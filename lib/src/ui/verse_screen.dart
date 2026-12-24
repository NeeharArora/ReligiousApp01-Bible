import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import 'modules.dart';
import 'verse_page.dart';

/// One verse on a screen of its own, with a way back.
class VerseScreen extends StatelessWidget {
  const VerseScreen({super.key, required this.verse});
  final Verse verse;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 46,
      backgroundColor: barColor,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    body: VersePage(verse: verse),
  );
}
