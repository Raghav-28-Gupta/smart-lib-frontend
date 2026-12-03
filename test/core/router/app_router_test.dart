// test/core/router/app_router_test.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_controller.dart';
import 'package:smartlib_frontend/features/auth/auth_screen.dart';
import 'package:smartlib_frontend/features/auth/forgot_password_screen.dart';
import 'package:smartlib_frontend/features/auth/reset_password_screen.dart';
import 'package:smartlib_frontend/features/auth/splash_screen.dart';
import 'package:smartlib_frontend/features/home/home_screen.dart';
import '../../support/fake_token_store.dart';
import '../../support/mock_overrides.dart';

/// Holds the startup session check open until [gate] completes, so a test can
/// observe the app while the check is still running.
class _GatedRestoreController extends AuthController {
  _GatedRestoreController(this.gate);
  final Completer<void> gate;

  @override
  Future<void> restoreSession() async {
    await gate.future;
    await super.restoreSession();
  }
}

void main() {
  testWidgets('starts on the auth screen when logged out', (tester) async {
    final container = ProviderContainer(overrides: mockRepositoryOverrides());
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: container.read(routerProvider),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('SmartLib'), findsOneWidget);
    expect(find.text('Log in'), findsWidgets);
    container.dispose();
  });

  testWidgets('holds on the splash while the session check runs, then moves to login', (tester) async {
    // While the check is unresolved the app doesn't know where the user
    // belongs -- it must show the splash, not a login screen they'd then be
    // yanked away from.
    final gate = Completer<void>();
    final container = ProviderContainer(overrides: [
      ...mockRepositoryOverrides(),
      authControllerProvider.overrideWith(() => _GatedRestoreController(gate)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: container.read(routerProvider),
      ),
    ));
    // Settling here also proves the splash, in place, animates nothing forever.
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Log in'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Log in'), findsWidgets);
  });

  testWidgets('logging in redirects to Home and shows the tab bar', (tester) async {
    final container = ProviderContainer(overrides: mockRepositoryOverrides());
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: container.read(routerProvider),
      ),
    ));
    await tester.enterText(find.byType(TextField).first, 'aditi.sharma@thapar.edu');
    await tester.enterText(find.byType(TextField).at(1), 'anything');
    await tester.tap(find.text('Log in').last);
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsWidgets); // tab bar label
    expect(find.byType(NavigationBar), findsOneWidget);
    container.dispose();
  });

  testWidgets('a saved session goes straight to Home, never showing login', (tester) async {
    final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
    final container = ProviderContainer(overrides: mockRepositoryOverrides(tokens: tokens));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: container.read(routerProvider),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Log in'), findsNothing);
    // Home starts the bookings grace-period timer; dispose inside the test
    // body, as the other Home-landing tests here do, so it's cancelled
    // before the binding checks for pending timers.
    container.dispose();
  });

  group('/forgot-password stays open', () {
    Future<void> pumpApp(WidgetTester tester, ProviderContainer container) =>
        tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: buildSmartLibTheme(),
            routerConfig: container.read(routerProvider),
          ),
        ));

    test('the open routes are the two password-reset pages', () {
      expect(kOpenRoutes, {'/forgot-password', '/reset-password'});
    });

    testWidgets('while the session is unknown', (tester) async {
      final gate = Completer<void>();
      final container = ProviderContainer(overrides: [
        ...mockRepositoryOverrides(),
        authControllerProvider.overrideWith(() => _GatedRestoreController(gate)),
      ]);
      addTearDown(container.dispose);
      await pumpApp(tester, container);
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsOneWidget);

      // Not sent back to the splash, though the session check is still running.
      container.read(routerProvider).go('/forgot-password');
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);

      // And not moved when the check ends with no session.
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    testWidgets('when logged out', (tester) async {
      final container = ProviderContainer(overrides: mockRepositoryOverrides());
      addTearDown(container.dispose);
      await pumpApp(tester, container);
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);

      container.read(routerProvider).go('/forgot-password');
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    testWidgets('when logged in', (tester) async {
      final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
      final container = ProviderContainer(overrides: mockRepositoryOverrides(tokens: tokens));
      addTearDown(container.dispose);
      await pumpApp(tester, container);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);

      // Not bounced to Home.
      container.read(routerProvider).go('/forgot-password');
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      // Home starts the bookings grace-period timer; dispose inside the test
      // body so it is cancelled before the binding checks for pending timers.
      container.dispose();
    });

    testWidgets('and reads the email from `extra`, ignoring anything but a string', (tester) async {
      final container = ProviderContainer(overrides: mockRepositoryOverrides());
      addTearDown(container.dispose);
      await pumpApp(tester, container);
      await tester.pumpAndSettle();
      String emailField() => tester.widget<TextField>(find.byType(TextField)).controller!.text;

      container.read(routerProvider).go('/forgot-password', extra: 'a@thapar.edu');
      await tester.pumpAndSettle();
      expect(emailField(), 'a@thapar.edu');

      container.read(routerProvider).go('/login');
      await tester.pumpAndSettle();
      container.read(routerProvider).go('/forgot-password', extra: 42);
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(emailField(), '');
    });
  });

  group('a reset link opens the reset page', () {
    // The web app is opened on `/reset-password?token=...` (the part after `#/`
    // in the emailed link), which is what the platform reports as its default route.
    Future<void> openLink(WidgetTester tester, ProviderContainer container, [String location = '/reset-password?token=abc']) {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
      addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
      return tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: buildSmartLibTheme(),
          routerConfig: container.read(routerProvider),
        ),
      ));
    }

    String? tokenShown(WidgetTester tester) => tester.widget<ResetPasswordScreen>(find.byType(ResetPasswordScreen)).token;

    void expectOnlyTheResetPage(WidgetTester tester, {String? token = 'abc'}) {
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(tokenShown(tester), token);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(AuthScreen), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
    }

    testWidgets('a reset link lands on its page while the session is still being checked', (tester) async {
      final gate = Completer<void>();
      final container = ProviderContainer(overrides: [
        ...mockRepositoryOverrides(),
        authControllerProvider.overrideWith(() => _GatedRestoreController(gate)),
      ]);
      addTearDown(container.dispose);
      await openLink(tester, container);
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).status, AuthStatus.unknown);
      expectOnlyTheResetPage(tester);

      // And not moved when the check ends with no session.
      gate.complete();
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
      expectOnlyTheResetPage(tester);
    });

    testWidgets('a reset link lands on its page when logged out', (tester) async {
      final container = ProviderContainer(overrides: mockRepositoryOverrides());
      addTearDown(container.dispose);
      await openLink(tester, container);
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
      expectOnlyTheResetPage(tester);
    });

    testWidgets('a reset link lands on its page when logged in', (tester) async {
      final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
      final container = ProviderContainer(overrides: mockRepositoryOverrides(tokens: tokens));
      addTearDown(container.dispose);
      await openLink(tester, container);
      await tester.pumpAndSettle();
      // Logged in, and not bounced to Home.
      expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
      expectOnlyTheResetPage(tester);
    });

    testWidgets('the token is handed over exactly as the address has it, and null when it has none', (tester) async {
      // 43 characters of base64url, as the backend writes it.
      const token = 'aB3_-xYz0123456789ABCDEFGHIJKLMNOPQRSTUV_-W';
      expect(token.length, 43);
      final container = ProviderContainer(overrides: mockRepositoryOverrides());
      addTearDown(container.dispose);
      await openLink(tester, container, '/reset-password?token=$token');
      await tester.pumpAndSettle();
      expectOnlyTheResetPage(tester, token: token);

      // Nothing after the path: no token. An empty one is an empty token. Both
      // reach the screen as they are; the screen turns them into "refused".
      container.read(routerProvider).go('/reset-password');
      await tester.pumpAndSettle();
      expectOnlyTheResetPage(tester, token: null);
      container.read(routerProvider).go('/reset-password?token=');
      await tester.pumpAndSettle();
      expectOnlyTheResetPage(tester, token: '');
    });

    testWidgets('a different link in the same tab starts the page over', (tester) async {
      final container = ProviderContainer(overrides: mockRepositoryOverrides());
      addTearDown(container.dispose);
      await openLink(tester, container);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'New password'), 'typed-for-the-old-link');
      expect(find.text('Change password'), findsOneWidget);

      // The address bar's hash changes to another link: the same page, a new token.
      container.read(routerProvider).go('/reset-password?token=def');
      await tester.pumpAndSettle();
      expectOnlyTheResetPage(tester, token: 'def');
      expect(tester.widget<TextField>(find.widgetWithText(TextField, 'New password')).controller!.text, '');

      // From an empty token (the refused view) to a real one: the form comes back.
      container.read(routerProvider).go('/reset-password');
      await tester.pumpAndSettle();
      expect(find.text('Change password'), findsNothing);
      container.read(routerProvider).go('/reset-password?token=ghi');
      await tester.pumpAndSettle();
      expectOnlyTheResetPage(tester, token: 'ghi');
      expect(find.text('Change password'), findsOneWidget);
    });
  });
}
