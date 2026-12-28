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

  /// The verse tapped on the Home Screen widget, until the feed shows it.
  final _wanted = ValueNotifier<String?>(null);
  late final StreamSubscription<String> _taps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _taps = state.widgets.openedVerses.listen((id) => _wanted.value = id);
  }

  @override
  void dispose() {
    _taps.cancel();
    _wanted.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) state.coffee.refresh();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    notifier: state,
    child: ListenableBuilder(
      listenable: state,
      builder: (_, _) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        home: FeedScreen(wanted: _wanted),
      ),
    ),
  );
}
