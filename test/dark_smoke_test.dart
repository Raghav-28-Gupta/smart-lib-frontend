// test/dark_smoke_test.dart
//
// Every routed screen, in the dark theme, on a logged-in app (the splash and the
// login screen, which are not behind a session, excepted). Each one must build and
// settle without throwing, and the theme the screen sees must be the dark one. A
// hard-coded light colour does not throw -- the per-screen tests pin the readable
// contrast -- but a screen that cannot build in dark, or that is not handed the dark
// theme at all, fails here.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_controller.dart';
import 'package:smartlib_frontend/features/auth/auth_screen.dart';
import 'package:smartlib_frontend/features/auth/splash_screen.dart';
import 'package:smartlib_frontend/features/bookings/booking_flow_screen.dart';
import 'package:smartlib_frontend/features/bookings/bookings_screen.dart';
import 'package:smartlib_frontend/features/catalog/book_detail_screen.dart';
import 'package:smartlib_frontend/features/catalog/search_screen.dart';
import 'package:smartlib_frontend/features/home/home_screen.dart';
import 'package:smartlib_frontend/features/loans/loans_screen.dart';
import 'package:smartlib_frontend/features/profile/profile_screen.dart';
import 'package:smartlib_frontend/features/recommendations/recommendations_screen.dart';
import 'support/fake_token_store.dart';
import 'support/mock_overrides.dart';

/// Holds the startup session check open forever, so the splash stays on screen:
/// once the check resolves the router moves off it.
class _NeverRestoreController extends AuthController {
  final Completer<void> _never = Completer<void>();

  @override
  Future<void> restoreSession() => _never.future;
}

/// A route, the screen that must be on it, and whether the student is signed in.
typedef _Route = ({String path, Type screen, bool signedIn});

// `b1` is a book the mock catalog has.
final _routes = <_Route>[
  (path: '/splash', screen: SplashScreen, signedIn: true),
  (path: '/login', screen: AuthScreen, signedIn: false),
  (path: '/home', screen: HomeScreen, signedIn: true),
  (path: '/search', screen: SearchScreen, signedIn: true),
  (path: '/loans', screen: LoansScreen, signedIn: true),
  (path: '/bookings', screen: BookingsScreen, signedIn: true),
  (path: '/profile', screen: ProfileScreen, signedIn: true),
  (path: '/book/b1', screen: BookDetailScreen, signedIn: true),
  (path: '/booking/new', screen: BookingFlowScreen, signedIn: true),
  (path: '/recommendations', screen: RecommendationsScreen, signedIn: true),
];

/// Pumps the whole app in the dark theme and goes to [route]. The caller owns
/// disposing the returned container (Home starts a timer, so it has to happen
/// inside the test body, not in a tear-down).
Future<ProviderContainer> _pumpDarkApp(WidgetTester tester, _Route route) async {
  final container = ProviderContainer(overrides: [
    ...mockRepositoryOverrides(
      tokens: route.signedIn ? TokenStore(InMemoryTokenPersistence('saved-jwt')) : null,
    ),
    if (route.path == '/splash') authControllerProvider.overrideWith(_NeverRestoreController.new),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: buildSmartLibTheme(),
      darkTheme: buildSmartLibTheme(Brightness.dark),
      themeMode: ThemeMode.dark,
      routerConfig: container.read(routerProvider),
    ),
  ));
  await tester.pumpAndSettle();
  // The splash is where the app starts, and where it stays while the check is open;
  // every other route is reached from there once the session check has resolved.
  if (route.path != '/splash') {
    container.read(routerProvider).go(route.path);
    await tester.pumpAndSettle();
  }
  return container;
}

void _expectDark(WidgetTester tester, _Route route) {
  expect(tester.takeException(), isNull, reason: '${route.path} threw while building in dark');
  final screen = find.byType(route.screen);
  expect(screen, findsOneWidget, reason: '${route.path} did not land on ${route.screen}');
  final theme = Theme.of(tester.element(screen));
  expect(theme.brightness, Brightness.dark, reason: '${route.path} is not in the dark theme');
  expect(theme.colorScheme.brightness, Brightness.dark);
}

void main() {
  group('dark theme', () {
    for (final route in _routes) {
      testWidgets('${route.path} builds and settles', (tester) async {
        final container = await _pumpDarkApp(tester, route);
        _expectDark(tester, route);
        container.dispose();
      });
    }
  });

  group('dark theme at 1200 px wide', () {
    for (final route in _routes.where((r) => r.path == '/loans' || r.path == '/booking/new')) {
      testWidgets('${route.path} builds and settles', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1200, 800);
        addTearDown(tester.view.reset);
        final container = await _pumpDarkApp(tester, route);
        _expectDark(tester, route);
        container.dispose();
      });
    }

    testWidgets('/loans is on the desktop layout, a rail instead of the bar', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);
      final container = await _pumpDarkApp(tester, _routes.firstWhere((r) => r.path == '/loans'));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      container.dispose();
    });
  });
}
