import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_layout.dart';
import 'package:smartlib_frontend/features/auth/auth_screen.dart';
import 'package:smartlib_frontend/features/auth/forgot_password_screen.dart';
import '../../support/contrast.dart';
import '../../support/mock_overrides.dart';

void main() {
  testWidgets(
      'submitting the login form with empty fields shows the validation message',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const AuthScreen(),
      ),
    ));
    await tester.tap(find.text('Log in').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter your email and password.'), findsOneWidget);
  });

  testWidgets('switching to Create account shows the registration fields',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const AuthScreen(),
      ),
    ));
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);
  });

  group('the restyled login', () {
    testWidgets('the login form is at most 420 wide at 1200 px and survives 2.0 text at 360 px', (tester) async {
      // Wide: a centred column, 420 wide, however wide the window.
      _size(tester, 1200, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      void expectColumn(Finder button) {
        // The segmented button (its type argument is private), the fields and the button.
        final modeSwitch = find.byWidgetPredicate((w) => w is SegmentedButton);
        final fields = find.byType(TextField);
        final parts = [modeSwitch, for (var i = 0; i < fields.evaluate().length; i++) fields.at(i), button];
        for (final part in parts) {
          expect(tester.getSize(part).width, 420);
          expect(tester.getCenter(part).dx, 600);
        }
      }

      expectColumn(find.widgetWithText(FilledButton, 'Log in'));
      // The same at the registration form.
      await tester.tap(find.text('Create account').first);
      await tester.pumpAndSettle();
      expectColumn(find.widgetWithText(FilledButton, 'Create account'));

      // Narrow, with the largest text: both forms lay out. Tall, so nothing is below the fold.
      _size(tester, 360, 2400);
      await tester.pumpWidget(_app(textScale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.widgetWithText(FilledButton, 'Create account')).width, 360 - 48);
      await tester.tap(find.text('Log in').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Log in'), findsNWidgets(2));
      expect(tester.getSize(find.widgetWithText(FilledButton, 'Log in')).width, 360 - 48);

      // And the validation message at that size.
      await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email and password.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wordmark is a 48 dp copper icon over SmartLib in headlineMedium, then the subtitle', (tester) async {
      _size(tester, 800, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      // The theme as the screen sees it (MaterialApp localises the text theme).
      final theme = Theme.of(tester.element(find.byType(AuthScreen)));
      final icon = tester.widget<Icon>(find.byIcon(Icons.menu_book));
      expect(icon.size, 48);
      expect(icon.color, theme.colorScheme.primary);
      expect(tester.widget<Text>(find.text('SmartLib')).style, theme.textTheme.headlineMedium);
      final subtitle = tester.widget<Text>(find.text('Central Library · Thapar Institute')).style!;
      expect(subtitle.fontSize, theme.textTheme.bodyMedium!.fontSize);
      expect(subtitle.color, theme.colorScheme.onSurfaceVariant);
    });

    testWidgets('the validation message is readable in light and dark', (tester) async {
      _size(tester, 800, 900);
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(_app(brightness: brightness));
        await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
        await tester.pumpAndSettle();

        final scheme = buildSmartLibTheme(brightness).colorScheme;
        final message = find.text('Enter your email and password.');
        final box = tester.widget<Container>(find.ancestor(of: message, matching: find.byType(Container)).first);
        final fill = (box.decoration! as BoxDecoration).color;
        final text = tester.widget<Text>(message).style!.color;
        expect(fill, scheme.errorContainer, reason: '$brightness');
        expect(text, scheme.onErrorContainer, reason: '$brightness');
        expect(contrastRatio(text!, fill!), greaterThanOrEqualTo(4.5), reason: '$brightness');
      }
    });

    testWidgets('a dark 320 px login with 2.0 text lays out without an exception', (tester) async {
      _size(tester, 320, 2400);
      await tester.pumpWidget(_app(textScale: 2, brightness: Brightness.dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Create account').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the buttons keep their types', (tester) async {
      _size(tester, 800, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Log in'), findsOneWidget);
      await tester.tap(find.text('Create account').first);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);
    });
  });

  group('the Forgot password? link', () {
    // The real router, logged out, so the link's push goes through the app's routes.
    Future<ProviderContainer> pumpLogin(WidgetTester tester) async {
      _size(tester, 800, 900);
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
      return container;
    }

    String forgotField(WidgetTester tester) =>
        tester.widget<TextField>(find.descendant(of: find.byType(ForgotPasswordScreen), matching: find.byType(TextField))).controller!.text;

    testWidgets('Forgot password? opens the forgot screen with the typed email', (tester) async {
      final container = await pumpLogin(tester);
      expect(find.byType(ForgotPasswordScreen), findsNothing);

      // Spaces around the typed email are trimmed on the way over.
      await tester.enterText(find.byType(TextField).first, '  a@thapar.edu ');
      await tester.tap(find.widgetWithText(TextButton, 'Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(forgotField(tester), 'a@thapar.edu');
      // The email travels in `extra`, never in the URL: not in the page's own
      // location, and not in the address bar (which a push leaves on /login).
      final router = container.read(routerProvider);
      expect(router.state.uri.toString(), '/forgot-password');
      expect(router.routeInformationProvider.value.uri.toString(), isNot(contains('thapar')));

      // It was pushed, so going back returns to login with its fields as they were.
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '  a@thapar.edu ');
    });

    testWidgets('with nothing typed it opens the forgot screen empty', (tester) async {
      await pumpLogin(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(forgotField(tester), '');
    });

    testWidgets('sits at the end of its row, between the password field and Log in', (tester) async {
      await pumpLogin(tester);

      final link = find.widgetWithText(TextButton, 'Forgot password?');
      final password = find.byType(TextField).at(1);
      final logIn = find.widgetWithText(FilledButton, 'Log in');
      expect(tester.getTopLeft(link).dy, greaterThanOrEqualTo(tester.getBottomLeft(password).dy));
      expect(tester.getBottomLeft(link).dy, lessThanOrEqualTo(tester.getTopLeft(logIn).dy));
      expect(tester.getTopRight(link).dx, tester.getTopRight(password).dx);
      // Only the login form has it.
      await tester.tap(find.text('Create account').first);
      await tester.pumpAndSettle();
      expect(link, findsNothing);
    });

    String loginField(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField).first).controller!.text;

    testWidgets('Back to log in returns to the login screen with the typed email', (tester) async {
      final container = await pumpLogin(tester);
      final router = container.read(routerProvider);

      // From the form.
      await tester.enterText(find.byType(TextField).first, 'a@thapar.edu');
      await tester.tap(find.widgetWithText(TextButton, 'Forgot password?'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Back to log in'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(loginField(tester), 'a@thapar.edu');
      expect(router.state.uri.toString(), '/login');

      // And from the sent view.
      await tester.tap(find.widgetWithText(TextButton, 'Forgot password?'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Back to log in'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(loginField(tester), 'a@thapar.edu');
      expect(router.state.uri.toString(), '/login');
    });

    testWidgets('Back to log in pops the page: the push that opened it completes', (tester) async {
      final container = await pumpLogin(tester);
      final router = container.read(routerProvider);
      var closed = false;
      router.push<void>('/forgot-password').then((_) => closed = true);
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(closed, isFalse);

      await tester.tap(find.widgetWithText(TextButton, 'Back to log in'));
      await tester.pumpAndSettle();

      expect(find.byType(AuthScreen), findsOneWidget);
      expect(closed, isTrue);
    });

    testWidgets('opened directly, with nothing under it, Back to log in still reaches the login screen', (tester) async {
      final container = await pumpLogin(tester);
      final router = container.read(routerProvider);

      router.go('/forgot-password');
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(router.canPop(), isFalse);
      await tester.tap(find.widgetWithText(TextButton, 'Back to log in'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(router.state.uri.toString(), '/login');

      // The same after sending.
      router.go('/forgot-password', extra: 'a@thapar.edu');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Back to log in'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(router.state.uri.toString(), '/login');
    });
  });

  testWidgets('the login validation message is the shared AuthErrorBanner', (tester) async {
    await tester.pumpWidget(_app());
    expect(find.byType(AuthErrorBanner), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text('Enter your email and password.')), findsOneWidget);
  });
}

Widget _app({double textScale = 1, Brightness brightness = Brightness.light}) => ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AuthScreen(),
      ),
    );

/// Sets the window to [width] x [height] logical pixels for this test.
void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
