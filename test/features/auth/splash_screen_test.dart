// test/features/auth/splash_screen_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/theme/smartlib_tokens.dart';
import 'package:smartlib_frontend/features/auth/splash_screen.dart';

void main() {
  testWidgets('shows the wordmark', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildSmartLibTheme(), home: const SplashScreen()));
    expect(find.text('SmartLib'), findsOneWidget);
  });

  testWidgets('settles -- nothing on it animates forever', (tester) async {
    // Every widget test that boots the app calls pumpAndSettle while the
    // splash is up. An indeterminate spinner never settles, so each of them
    // would hang for the default 10-minute timeout. A short timeout here
    // turns that regression into one fast, obvious failure.
    await tester.pumpWidget(MaterialApp(theme: buildSmartLibTheme(), home: const SplashScreen()));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
  });

  testWidgets('shows a 48 dp copper icon over the wordmark in headlineMedium, centred on the canvas', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(MaterialApp(theme: buildSmartLibTheme(brightness), home: const SplashScreen()));
      await tester.pumpAndSettle();
      // The theme as the screen sees it (MaterialApp localises the text theme).
      final theme = Theme.of(tester.element(find.byType(SplashScreen)));

      final icon = tester.widget<Icon>(find.byIcon(Icons.menu_book));
      expect(icon.size, 48, reason: '$brightness');
      expect(icon.color, theme.colorScheme.primary, reason: '$brightness');
      expect(tester.widget<Text>(find.text('SmartLib')).style, theme.textTheme.headlineMedium, reason: '$brightness');
      // The icon and the wordmark are centred together on the window.
      final window = tester.getRect(find.byType(Scaffold));
      final block = tester.getRect(find.byIcon(Icons.menu_book)).expandToInclude(tester.getRect(find.text('SmartLib')));
      expect(block.center.dx, window.center.dx, reason: '$brightness');
      expect(block.center.dy, closeTo(window.center.dy, 1), reason: '$brightness');
      // On the page canvas, which the theme sets for every Scaffold.
      final canvas = brightness == Brightness.dark ? SmartLibTokens.dark.canvas : SmartLibTokens.light.canvas;
      final surface = tester.widget<Material>(find.descendant(of: find.byType(Scaffold), matching: find.byType(Material)).first);
      expect(surface.color, canvas, reason: '$brightness');
    }
  });

  testWidgets('stays static: no progress indicator and no running animation', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildSmartLibTheme(), home: const SplashScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
