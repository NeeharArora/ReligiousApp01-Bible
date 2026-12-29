import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/app.dart';
import 'src/app_state.dart';
import 'src/data/content.dart';
import 'src/services/bible_store.dart';
import 'src/services/coffee.dart';
import 'src/services/shop.dart';
import 'src/services/widget_bridge.dart';

/// Builds for the simulator set this, because nothing can be bought there.
/// Never set it for an App Store build.
const _simulatedShop = bool.fromEnvironment('SIMULATED_SHOP');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  final support = await getApplicationSupportDirectory();
  final coffee = Coffee(_simulatedShop ? SimulatedShop() : AppStoreShop())
    ..start();
  final verses = await loadVerses(rootBundle);
  final state = AppState(
    prefs: prefs,
    verses: verses,
    whole: await loadWholeBible(rootBundle, verses),
    bibles: BibleStore(
      bundle: rootBundle,
      directory: Directory('${support.path}/bibles'),
    ),
    coffee: coffee,
    widgets: HomeScreenWidgetBridge(),
  );
  await state.start();
  runApp(VerseApp(state: state));
}
