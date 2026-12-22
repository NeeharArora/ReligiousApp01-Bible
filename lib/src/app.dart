import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/home_screen.dart';
import 'ui/welcome_screen.dart';

/// Placeholder until the app has a name.
const appName = 'Verse Cards';

class VerseApp extends StatelessWidget {
  const VerseApp({super.key, required this.state});
  final AppState state;

  static ThemeData _theme(Brightness brightness) {
    final light = brightness == Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4B2A7B),
      brightness: brightness,
      surface: light ? const Color(0xFFF7F4F9) : const Color(0xFF141019),
    );
    final base = ThemeData(colorScheme: scheme);
    TextStyle? serif(TextStyle? s, double size) => s?.copyWith(
      fontFamily: 'EBGaramond',
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.15,
    );
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        scrolledUnderElevation: 0,
      ),
      textTheme: base.textTheme.copyWith(
        headlineMedium: serif(base.textTheme.headlineMedium, 32),
        titleLarge: serif(base.textTheme.titleLarge, 24),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppScope(
    notifier: state,
    child: MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: ListenableBuilder(
        listenable: state,
        builder: (_, _) =>
            state.welcomed ? const HomeScreen() : const WelcomeScreen(),
      ),
    ),
  );
}
