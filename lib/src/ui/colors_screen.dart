import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'card_theme.dart';
import 'modules.dart';

/// Chooses the colors of the verses and of the widget.
class ColorsScreen extends StatelessWidget {
  const ColorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AppPage(
      title: 'Colors',
      intro: 'For the verses and the widget.',
      children: [
        Tile(
          title: 'A set of colors',
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
          child: PalettePicker(chosen: state.color, onChosen: state.setColor),
        ),
        Tile(
          title: 'Or one color',
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ColorPicker(chosen: state.color, onChosen: state.setColor),
              for (final t in verseCardThemes)
                if (t.id == state.color)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                    child: Text(
                      '${t.name}, for ${t.meaning}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
