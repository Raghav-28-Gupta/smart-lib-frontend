// test/core/router/app_shell_test.dart
//
// The tab shell: a docked NavigationBar below 840 dp, a NavigationRail from it up,
// the tab content in a centred column, and the new tab fading in. The default
// 800 x 600 window is the phone layout; 1200 wide is the expanded one.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/ui/confirm_dialog.dart';
import 'package:smartlib_frontend/core/ui/ui_controller.dart';
import 'package:smartlib_frontend/features/bookings/bookings_screen.dart';
import 'package:smartlib_frontend/features/catalog/search_screen.dart';
import 'package:smartlib_frontend/features/home/home_screen.dart';
import 'package:smartlib_frontend/features/loans/loans_screen.dart';
import 'package:smartlib_frontend/features/profile/profile_screen.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import '../../support/fake_token_store.dart';
import '../../support/mock_overrides.dart';

const _phone = Size(800, 600);
const _wide = Size(1200, 800);
const _labels = ['Home', 'Search', 'Loans', 'Bookings', 'Profile'];
const _screens = <Type>[HomeScreen, SearchScreen, LoansScreen, BookingsScreen, ProfileScreen];

/// The logged-in app, as `app_router_test.dart` pumps it, in a window of [size]
/// (one device pixel per logical pixel, so the size is the layout width).
Future<ProviderContainer> _pumpApp(WidgetTester tester, {Size size = _phone}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
  final container = ProviderContainer(overrides: mockRepositoryOverrides(tokens: tokens));
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildSmartLibTheme(), routerConfig: container.read(routerProvider)),
  ));
  await tester.pumpAndSettle();
  return container;
}

Finder _inBar(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));
Finder _inRail(String label) => find.descendant(of: find.byType(NavigationRail), matching: find.text(label));

/// The shell's own fade: the outermost FadeTransition inside the content column
/// (a pushed page's transition, if any, sits further in).
double _tabOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(find.descendant(of: find.byType(ContentWidth), matching: find.byType(FadeTransition)).first)
    .opacity
    .value;

void main() {
  testWidgets('at 800 px the shell shows the docked NavigationBar with five labelled tabs', (tester) async {
    final container = await _pumpApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations, hasLength(5));
    expect(bar.selectedIndex, 0);
    for (final label in _labels) {
      expect(_inBar(label), findsOneWidget, reason: label);
    }
    // The dialog host rides in the shell's Stack in this layout too.
    expect(find.byType(ConfirmDialogHost), findsOneWidget);
    container.dispose();
  });

  testWidgets('the docked bar has a 1 dp outlineVariant hairline on top and is still 72 high', (tester) async {
    final container = await _pumpApp(tester);
    final bar = find.byType(NavigationBar);
    final scheme = Theme.of(tester.element(bar)).colorScheme;

    // Painted over the bar's top edge (a foreground decoration), so it adds no height.
    final hairline = find.ancestor(
      of: bar,
      matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.position == DecorationPosition.foreground),
    );
    expect(hairline, findsWidgets);
    expect(tester.getRect(hairline.first), tester.getRect(bar), reason: 'it wraps the bar, nothing more');
    final border = (tester.widget<DecoratedBox>(hairline.first).decoration as BoxDecoration).border! as Border;
    expect(border.top.color, scheme.outlineVariant);
    expect(border.top.width, 1);
    expect([border.left, border.right, border.bottom], everyElement(BorderSide.none), reason: 'the top edge only');

    expect(tester.getSize(bar).height, 72);
    expect(tester.getSize(hairline.first).height, 72);
    container.dispose();
  });

  testWidgets('at 1200 px the shell shows a NavigationRail and no NavigationBar', (tester) async {
    final container = await _pumpApp(tester, size: _wide);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.destinations, hasLength(5));
    expect(rail.selectedIndex, 0);
    for (final label in _labels) {
      expect(_inRail(label), findsOneWidget, reason: label);
    }
    expect(find.byType(ConfirmDialogHost), findsOneWidget);

    // The rail's leading is a 40 dp primary tile, radius 12, with an onPrimary
    // book icon, and nothing for a screen reader to say about it.
    final scheme = Theme.of(tester.element(find.byType(NavigationRail))).colorScheme;
    final book = find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byWidgetPredicate((w) => w is Icon && w.icon == Icons.menu_book && w.color == scheme.onPrimary),
    );
    expect(book, findsOneWidget);
    final tile = find.ancestor(of: book, matching: find.byType(DecoratedBox)).first;
    expect(tester.getSize(tile), const Size(40, 40));
    final decoration = tester.widget<DecoratedBox>(tile).decoration as BoxDecoration;
    expect(decoration.color, scheme.primary);
    expect(decoration.borderRadius, BorderRadius.circular(12));
    expect(find.ancestor(of: book, matching: find.byType(ExcludeSemantics)), findsWidgets);
    container.dispose();
  });

  testWidgets('in a wide but short window the rail scrolls instead of overflowing', (tester) async {
    final container = await _pumpApp(tester, size: const Size(1200, 360));
    expect(tester.takeException(), isNull);

    // The last destination is below the fold; scrolling the rail brings it up.
    await tester.ensureVisible(_inRail('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(_inRail('Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex, 4);
    expect(tester.takeException(), isNull);
    container.dispose();
  });

  testWidgets('from 840 px up the content sits in a centred column of at most 720', (tester) async {
    final container = await _pumpApp(tester, size: _wide);
    await tester.tap(_inRail('Loans'));
    await tester.pumpAndSettle();

    // The column is centred in what the rail (at least its 84 minimum, wider if a
    // label needs it) and the 1 dp divider leave.
    final rail = tester.getSize(find.byType(NavigationRail)).width;
    expect(rail, greaterThanOrEqualTo(84));
    final loans = find.byType(LoansScreen);
    expect(tester.getSize(loans).width, 720);
    expect(tester.getCenter(loans).dx, closeTo(rail + 1 + (1200 - rail - 1) / 2, 0.5));
    container.dispose();
  });

  testWidgets('each rail destination opens the same screen as the bar', (tester) async {
    final container = await _pumpApp(tester);
    for (var i = 0; i < _labels.length; i++) {
      await tester.tap(_inBar(_labels[i]));
      await tester.pumpAndSettle();
      expect(find.byType(_screens[i]), findsOneWidget, reason: 'bar: ${_labels[i]}');
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, i);
    }

    tester.view.physicalSize = _wide;
    await tester.pumpAndSettle();
    await tester.tap(_inRail('Home'));
    await tester.pumpAndSettle();
    for (var i = 0; i < _labels.length; i++) {
      await tester.tap(_inRail(_labels[i]));
      await tester.pumpAndSettle();
      expect(find.byType(_screens[i]), findsOneWidget, reason: 'rail: ${_labels[i]}');
      expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex, i);
    }
    container.dispose();
  });

  testWidgets('resizing from 800 to 1200 on My Loans keeps Loans selected and throws nothing', (tester) async {
    final container = await _pumpApp(tester);
    await tester.tap(_inBar('Loans'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    final before = tester.state(find.byType(LoansScreen));
    // Below 840 the screen fills the height above the bar (72 high).
    expect(tester.getSize(find.byType(LoansScreen)).height, 600 - 72);

    // Across 840: the bar goes, the rail comes, Loans stays selected, and it is
    // the same screen (its State survives), not a rebuilt one.
    tester.view.physicalSize = _wide;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex, 2);
    expect(find.byType(LoansScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(tester.state(find.byType(LoansScreen)), same(before));
    expect(tester.getSize(find.byType(LoansScreen)).height, 800);
    expect(find.byType(ConfirmDialogHost), findsOneWidget);

    // And back again, with the same screen once more, still filling the height.
    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    expect(find.byType(LoansScreen), findsOneWidget);
    expect(tester.state(find.byType(LoansScreen)), same(before));
    expect(tester.getSize(find.byType(LoansScreen)).height, 600 - 72);
    expect(find.byType(ConfirmDialogHost), findsOneWidget);
    container.dispose();
  });

  testWidgets('a dialog open while the window crosses 840 dp still closes afterwards', (tester) async {
    final container = await _pumpApp(tester);
    container.read(uiControllerProvider.notifier).showReliabilityInfo();
    await tester.pumpAndSettle();
    expect(find.text('How reliability works'), findsOneWidget);

    // The dialog host is the same element on both sides of 840, so it still knows
    // its dialog is open and can close it.
    tester.view.physicalSize = _wide;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('How reliability works'), findsOneWidget);
    container.read(uiControllerProvider.notifier).closeDialog();
    await tester.pumpAndSettle();
    expect(find.text('How reliability works'), findsNothing);
    container.dispose();
  });

  testWidgets('right after tapping Loans there is one LoansScreen and no HomeScreen', (tester) async {
    final container = await _pumpApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(_inBar('Loans'));
    await tester.pump(); // one frame: the fade has only begun
    expect(find.byType(LoansScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    // The leaving tab is not merely hidden: a frame later it is out of the tree.
    await tester.pump();
    expect(find.byType(HomeScreen, skipOffstage: false), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(LoansScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsNothing);
    container.dispose();
  });

  testWidgets('the new tab fades in over 200 ms, or at once under reduce motion', (tester) async {
    final container = await _pumpApp(tester);
    expect(_tabOpacity(tester), 1.0);

    await tester.tap(_inBar('Loans'));
    await tester.pump();
    expect(_tabOpacity(tester), 0.0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_tabOpacity(tester), allOf(greaterThan(0.0), lessThan(1.0)));
    await tester.pump(const Duration(milliseconds: 99));
    expect(_tabOpacity(tester), lessThan(1.0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_tabOpacity(tester), 1.0);
    expect(Motion.tab, const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Re-tapping the open tab is no change of location: no new fade.
    await tester.tap(_inBar('Loans'));
    await tester.pump();
    expect(_tabOpacity(tester), 1.0);

    // Under reduce motion the new tab is there at full opacity in the first frame.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    await tester.tap(_inBar('Bookings'));
    await tester.pump();
    expect(find.byType(BookingsScreen), findsOneWidget);
    expect(_tabOpacity(tester), 1.0);
    container.dispose();
  });

  testWidgets('choosing a tab sends a selection click', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final container = await _pumpApp(tester);
    calls.clear();

    await tester.tap(_inBar('Loans'));
    await tester.pumpAndSettle();
    final haptics = calls.where((c) => c.method == 'HapticFeedback.vibrate').toList();
    expect(haptics, hasLength(1));
    expect(haptics.single, isMethodCall('HapticFeedback.vibrate', arguments: 'HapticFeedbackType.selectionClick'));
    expect(find.byType(LoansScreen), findsOneWidget, reason: 'the tap still opens the tab');

    // The rail gives the same click.
    tester.view.physicalSize = _wide;
    await tester.pumpAndSettle();
    calls.clear();
    await tester.tap(_inRail('Bookings'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'HapticFeedback.vibrate'), hasLength(1));
    expect(find.byType(BookingsScreen), findsOneWidget);
    container.dispose();
  });
}
