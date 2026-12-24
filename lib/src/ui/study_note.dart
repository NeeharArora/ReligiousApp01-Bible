import 'package:material_ui/material_ui.dart';

import '../data/content.dart';

/// The credit that the CC BY-SA 4.0 license asks for. Keep it with the notes.
const studyNoteCredit =
    'Aquifer Open Study Notes © 2026 Mission Mutual, adapted from Tyndale '
    'Open Study Notes © 2023 Tyndale House Publishers. License: CC BY-SA 4.0.';

/// Opens the second note of a verse, with its credit.
Future<void> showStudyNote(
  BuildContext context,
  StudyNote note,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) {
    final text = Theme.of(sheet).textTheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        28 + MediaQuery.paddingOf(sheet).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Study note on ${note.title}', style: text.titleLarge),
          ),
          const SizedBox(height: 12),
          Text(note.text, style: text.bodyLarge),
          const SizedBox(height: 16),
          Text(studyNoteCredit, style: text.bodyMedium?.copyWith(fontSize: 13)),
        ],
      ),
    );
  },
);
