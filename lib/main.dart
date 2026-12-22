import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/app.dart';
import 'src/app_state.dart';
import 'src/data/content.dart';
import 'src/services/access.dart';
import 'src/services/bible_store.dart';
import 'src/services/first_open.dart';
import 'src/services/shop.dart';
import 'src/services/widget_bridge.dart';

/// Builds for testing without a paid Apple Developer account set this.
/// Never set it for an App Store build.
const _simulatedShop = bool.fromEnvironment('SIMULATED_SHOP');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  final support = await getApplicationSupportDirectory();
  final Shop shop = _simulatedShop ? SimulatedShop() : AppStoreShop();
  final access = Access(prefs, shop, KeychainFirstOpen());
  await access.start();
  await shop.start();
  final state = AppState(
    prefs: prefs,
    verses: await loadVerses(rootBundle),
    bibles: BibleStore(
      bundle: rootBundle,
      directory: Directory('${support.path}/bibles'),
    ),
    access: access,
    widgets: HomeScreenWidgetBridge(),
  );
  await state.start();
  runApp(VerseApp(state: state));
}
