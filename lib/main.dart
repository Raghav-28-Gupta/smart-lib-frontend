// lib/main.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/smartlib_theme.dart';
import 'core/theme/theme_mode.dart';
import 'core/ui/toast_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // Read before the first frame, so a stored Dark on a light device opens dark.
  final launchThemeMode = await readThemeModeForLaunch(PrefsThemeModeStore());
  runApp(ProviderScope(
    overrides: [launchThemeModeProvider.overrideWithValue(launchThemeMode)],
    child: const SmartLibApp(),
  ));
}

/// Adds the licences of the two bundled typefaces to the licence page. The SIL Open
/// Font License asks for it to travel with the fonts. The texts are read from the
/// asset bundle only when the page is opened.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/OFL-Inter.txt'));
    yield LicenseEntryWithLineBreaks(['Fraunces'], await rootBundle.loadString('assets/fonts/OFL-Fraunces.txt'));
  });
}

class SmartLibApp extends ConsumerWidget {
  const SmartLibApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SmartLib',
      theme: buildSmartLibTheme(),
      darkTheme: buildSmartLibTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      builder: withToasts,
    );
  }
}
