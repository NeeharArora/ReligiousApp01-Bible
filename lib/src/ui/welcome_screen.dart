import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'bible_list.dart';
import 'unlock_screen.dart';

/// First launch: choose a Bible, then see the trial.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 48, 28, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Choose your Bible', style: text.headlineMedium),
              const SizedBox(height: 10),
              Text(
                'Your cards and widget will use it. You can change it at any '
                'time in Settings, where more Bibles can be downloaded.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 20),
              const BibleList(builtInOnly: true),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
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
            ],
          ),
        ),
      ),
    );
  }
}
