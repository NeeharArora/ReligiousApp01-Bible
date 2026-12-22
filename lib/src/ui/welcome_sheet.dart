import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'modules.dart';
import 'settings_screen.dart';

/// Shown once over the verses. It says what is free, for how long, what
/// happens afterwards and what it costs. Nothing has to be started.
class WelcomeSheet extends StatelessWidget {
  const WelcomeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shop = AppScope.of(context).access.shop;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 4, 28, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Free for your first 7 days', style: text.headlineMedium),
            const SizedBox(height: 14),
            FutureBuilder(
              future: shop.unlockPrice().onError((_, _) => null),
              builder: (context, price) => Text(
                'Everything is open. After 7 days the whole app locks, and '
                'you can buy it once'
                '${price.data == null ? '' : ' for ${price.data}'}. '
                'It is not a subscription, and you are never charged '
                'automatically.',
                style: text.bodyLarge,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Start reading'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                openScreen(context, const SettingsScreen());
              },
              child: const Text('Choose your Bible and colors'),
            ),
          ],
        ),
      ),
    );
  }
}
