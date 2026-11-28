// test/app_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/theme/theme_mode.dart';
import 'package:smartlib_frontend/core/ui/toast_overlay.dart';
import 'package:smartlib_frontend/core/ui/ui_controller.dart';
import 'package:smartlib_frontend/main.dart';
import 'support/contrast.dart';
import 'support/fake_theme_mode_store.dart';
import 'support/mock_overrides.dart';

/// A message long enough to fill a toast's widest allowed box and wrap.
const _long = 'The library server could not be reached just now, so nothing was changed. '
    'Check your connection and try again in a moment, or ask at the desk if it keeps happening.';

/// The logged-out app (its login screen is outside the tab shell, a convenient
/// witness) in a window of [size], one device pixel per logical pixel.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(800, 600),
  ThemeMode mode = ThemeMode.system,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: mockRepositoryOverrides(themeMode: InMemoryThemeModeStore(mode)));
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SmartLibApp()));
  await tester.pumpAndSettle();
  return container;
}

/// The box a toast with [message] is drawn in.
Finder _toastBox(String message) => find.ancestor(of: find.text(message), matching: find.byType(Material)).first;

void main() {
  testWidgets('with Dark stored on a light device, the very first frame is already dark', (tester) async {
    final container = ProviderContainer(overrides: [
      ...mockRepositoryOverrides(themeMode: InMemoryThemeModeStore(ThemeMode.dark)),
      launchThemeModeProvider.overrideWithValue(ThemeMode.dark),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SmartLibApp()));

    // One frame, no settling: what the student sees at launch.
    expect(tester.platformDispatcher.platformBrightness, Brightness.light);
    expect(Theme.of(tester.element(find.byType(Navigator).first)).brightness, Brightness.dark);
    await tester.pumpAndSettle();
  });

  testWidgets('a toast still clears 2.4 s after it appeared when the window changes meanwhile', (tester) async {
    final container = await _pumpApp(tester);
    container.read(uiControllerProvider.notifier).showToast('Saved.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));

    // A resize rebuilds the toast; that must not start its 2.4 s again.
    tester.view.physicalSize = const Size(790, 600);
    await tester.pump();
    expect(find.text('Saved.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Saved.'), findsNothing);
  });

  testWidgets('a toast set before the app is on screen still clears after 2.4 s', (tester) async {
    final container = ProviderContainer(overrides: mockRepositoryOverrides());
    addTearDown(container.dispose);
    container.read(uiControllerProvider.notifier).showToast('Early.');
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SmartLibApp()));
    await tester.pump();
    expect(find.text('Early.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2450));
    expect(find.text('Early.'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('a new message replacing a toast gets its own full 2.4 s', (tester) async {
    final container = await _pumpApp(tester);
    final ui = container.read(uiControllerProvider.notifier);
    ui.showToast('First.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));
    ui.showToast('Second.');
    await tester.pump();

    // 4.0 s after the first: its timer must not have cleared the second.
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('Second.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Second.'), findsNothing);
  });

  testWidgets('toasts show on screens outside the tab shell', (tester) async {
    // The book detail and booking flow screens are pushed over the shell, so
    // a toast host inside the shell would sit underneath them. The login
    // screen is outside the shell too, which makes it a convenient witness.
    final container = ProviderContainer(overrides: mockRepositoryOverrides());
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SmartLibApp()));
    await tester.pumpAndSettle();
    expect(find.text('Log in'), findsWidgets);

    container.read(uiControllerProvider.notifier).showToast("Can't reach the library server.");
    await tester.pump();
    expect(find.text("Can't reach the library server."), findsOneWidget);

    await tester.pump(const Duration(seconds: 3)); // let it clear
    expect(find.text("Can't reach the library server."), findsNothing);
  });

  testWidgets('a toast uses the inverse surface colours, at 1200 px at most 420 wide and 24 from the bottom', (tester) async {
    final container = await _pumpApp(tester, size: const Size(1200, 800));

    container.read(uiControllerProvider.notifier).showToast(_long);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250)); // arrived: not mid-rise
    expect(find.text(_long), findsOneWidget);

    final scheme = Theme.of(tester.element(find.text(_long))).colorScheme;
    final box = _toastBox(_long);
    final material = tester.widget<Material>(box);
    expect(material.color, scheme.inverseSurface);
    expect(material.borderRadius, BorderRadius.circular(12));
    expect(tester.widget<Text>(find.text(_long)).style!.color, scheme.onInverseSurface);

    expect(tester.getSize(box).width, 420, reason: 'a long message fills the widest box');
    expect(tester.getBottomLeft(box).dy, 800 - 24);
    expect(tester.getCenter(box).dx, closeTo(600, 0.01), reason: 'centred in the window');

    // A short message keeps its own width, still centred.
    container.read(uiControllerProvider.notifier).showToast('Saved.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getSize(_toastBox('Saved.')).width, lessThan(420));
    expect(tester.getCenter(_toastBox('Saved.')).dx, closeTo(600, 0.01));

    await tester.pump(const Duration(seconds: 3)); // let it clear
  });

  testWidgets('below 840 a toast spans the width less 16 each side and clears the 72 dp bar by 12', (tester) async {
    final container = await _pumpApp(tester);

    container.read(uiControllerProvider.notifier).showToast(_long);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final box = _toastBox(_long);
    expect(tester.getTopLeft(box).dx, 16);
    expect(tester.getTopRight(box).dx, 800 - 16);
    expect(tester.getBottomLeft(box).dy, 600 - (72 + 12));
    await tester.pump(const Duration(seconds: 3)); // let it clear
  });

  testWidgets('a toast fades in and rises 8 dp over 250 ms, and is there at once under reduce motion', (tester) async {
    final container = await _pumpApp(tester);
    double opacity() => tester.widget<Opacity>(find.ancestor(of: find.text('Saved.'), matching: find.byType(Opacity)).first).opacity;
    double bottom() => tester.getBottomLeft(_toastBox('Saved.')).dy;

    container.read(uiControllerProvider.notifier).showToast('Saved.');
    await tester.pump();
    expect(opacity(), 0.0);
    expect(bottom(), 600 - 84 + 8);
    await tester.pump(const Duration(milliseconds: 125));
    expect(opacity(), allOf(greaterThan(0.0), lessThan(1.0)));
    expect(bottom(), allOf(greaterThan(600 - 84), lessThan(600 - 84 + 8)));
    await tester.pump(const Duration(milliseconds: 125));
    expect(opacity(), 1.0);
    expect(bottom(), 600 - 84);
    await tester.pump(const Duration(seconds: 3)); // let it clear

    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    container.read(uiControllerProvider.notifier).showToast('Done.');
    await tester.pump();
    expect(find.text('Done.'), findsOneWidget);
    expect(tester.widget<Opacity>(find.ancestor(of: find.text('Done.'), matching: find.byType(Opacity)).first).opacity, 1.0);
    expect(tester.getBottomLeft(_toastBox('Done.')).dy, 600 - 84);
    await tester.pump(const Duration(seconds: 3)); // let it clear
  });

  testWidgets('a tap where a toast shows reaches the button beneath it; the toast is still read out', (tester) async {
    // At a large text size a sheet's Send can sit under the toast's spot, and a toast
    // that took the tap would block it for 2.4 s.
    final semantics = tester.ensureSemantics();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: mockRepositoryOverrides());
    addTearDown(container.dispose);
    var taps = 0;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        builder: withToasts,
        home: Scaffold(body: SizedBox.expand(child: TextButton(onPressed: () => taps++, child: const Text('Beneath')))),
      ),
    ));

    container.read(uiControllerProvider.notifier).showToast('Saved.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Saved.'), findsOneWidget);
    expect(find.bySemanticsLabel('Saved.'), findsOneWidget, reason: 'a screen reader still reads the toast');

    await tester.tapAt(tester.getCenter(_toastBox('Saved.')));
    await tester.pump();
    expect(taps, 1, reason: 'the tap went through the toast to the button');
    expect(find.text('Saved.'), findsOneWidget, reason: 'and the toast stays for its time');

    await tester.pump(const Duration(seconds: 3)); // let it clear
    semantics.dispose();
  });

  testWidgets('in dark a toast takes the dark scheme inverse colours and is readable', (tester) async {
    final container = await _pumpApp(tester, mode: ThemeMode.dark);

    container.read(uiControllerProvider.notifier).showToast('Dark toast.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final scheme = Theme.of(tester.element(find.text('Dark toast.'))).colorScheme;
    expect(scheme.brightness, Brightness.dark, reason: 'the stored choice reached the app');
    final fill = tester.widget<Material>(_toastBox('Dark toast.')).color!;
    final text = tester.widget<Text>(find.text('Dark toast.')).style!.color!;
    expect(fill, scheme.inverseSurface);
    expect(text, scheme.onInverseSurface);
    expect(contrastRatio(fill, text), greaterThanOrEqualTo(4.5));
    await tester.pump(const Duration(seconds: 3)); // let it clear
  });
}
