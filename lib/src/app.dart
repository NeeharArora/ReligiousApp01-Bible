import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/home_screen.dart';
import 'ui/modules.dart';
import 'ui/welcome_screen.dart';

/// Placeholder until the app has a name.
const appName = 'Verse Cards';

class VerseApp extends StatelessWidget {
  const VerseApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
    notifier: state,
    child: MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: ListenableBuilder(
        listenable: state,
        builder: (_, _) =>
            state.welcomed ? const HomeScreen() : const WelcomeScreen(),
      ),
    ),
  );
}
