import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'services/access.dart';
import 'ui/home_screen.dart';
import 'ui/modules.dart';
import 'ui/unlock_screen.dart';

/// The name under the icon and in the App Store.
const appName = 'Daily Bible 4u';

class VerseApp extends StatefulWidget {
  const VerseApp({super.key, required this.state});
  final AppState state;

  @override
  State<VerseApp> createState() => _VerseAppState();
}

class _VerseAppState extends State<VerseApp> with WidgetsBindingObserver {
  AppState get state => widget.state;
  Timer? _trialEnd;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.access.addListener(_waitForTrialEnd);
    _waitForTrialEnd();
  }

  @override
  void dispose() {
    _trialEnd?.cancel();
    state.access.removeListener(_waitForTrialEnd);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) state.access.refresh();
  }

  /// Locks the app on time, also when it stays open.
  void _waitForTrialEnd() {
    _trialEnd?.cancel();
    final left = state.access.trialTimeLeft;
    _trialEnd = left == null ? null : Timer(left, state.access.timeIsUp);
  }

  @override
  Widget build(BuildContext context) => AppScope(
    notifier: state,
    child: ListenableBuilder(
      listenable: state,
      builder: (_, _) {
        final access = state.access;
        final locked = access.level == AccessLevel.ended;
        return MaterialApp(
          // Starting the trial, locking or unlocking starts again from the first screen, so no
          // other screen stays open on top.
          key: ValueKey((access.isOpen, locked)),
          title: appName,
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          home: locked ? const UnlockScreen() : const HomeScreen(),
        );
      },
    ),
  );
}
