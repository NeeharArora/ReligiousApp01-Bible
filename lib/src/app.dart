import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/feed_screen.dart';
import 'ui/modules.dart';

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

  /// The verse tapped on the Home Screen widget, until the feed shows it.
  final _wanted = ValueNotifier<String?>(null);
  late final StreamSubscription<String> _taps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.access.addListener(_waitForTrialEnd);
    _waitForTrialEnd();
    _taps = state.widgets.openedVerses.listen((id) => _wanted.value = id);
  }

  @override
  void dispose() {
    _taps.cancel();
    _wanted.dispose();
    _trialEnd?.cancel();
    state.access.removeListener(_waitForTrialEnd);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) state.access.refresh();
  }

  /// Goes back to the free verses on time, also when it stays open.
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
      builder: (_, _) => MaterialApp(
        // When the trial starts or ends, the app begins again with the feed,
        // so no other screen stays open on top.
        key: ValueKey(state.access.isOpen),
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        home: FeedScreen(wanted: _wanted),
      ),
    ),
  );
}
