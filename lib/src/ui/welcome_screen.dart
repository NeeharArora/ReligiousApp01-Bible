import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'bible_list.dart';
import 'modules.dart';
import 'unlock_screen.dart';

/// First launch: choose a Bible, then see the trial.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AppPage(
      showBack: false,
      title: 'Choose your Bible',
      intro:
          'Your cards and widget will use it. You can change it at any time in '
          'Settings, where more Bibles can be downloaded.',
      footer: FilledButton(
        onPressed: () => openScreen(
          context,
          Builder(
            builder: (context) => UnlockScreen(
              onDone: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                state.finishWelcome();
              },
            ),
          ),
        ),
        child: const Text('Continue'),
      ),
      children: const [
        Tile(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: BibleList(builtInOnly: true),
        ),
      ],
    );
  }
}
