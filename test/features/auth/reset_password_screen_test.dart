import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_controller.dart';
import 'package:smartlib_frontend/features/auth/auth_layout.dart';
import 'package:smartlib_frontend/features/auth/auth_repository.dart';
import 'package:smartlib_frontend/features/auth/auth_screen.dart';
import 'package:smartlib_frontend/features/auth/forgot_password_screen.dart';
import 'package:smartlib_frontend/features/auth/reset_password_screen.dart';
import 'package:smartlib_frontend/features/home/home_screen.dart';
import '../../support/fake_token_store.dart';
import '../../support/mock_overrides.dart';

/// What the mock answers when a test sets no result: the server's reset copy.
const _serverMessage = 'Your password has been changed. Log in with your new password.';

const _tooShort = 'Password must be at least 8 characters';
const _mismatch = "The passwords don't match";
const _networkFailure = 'Could not reach the server. Check your connection and try again.';

final _newPassword = find.widgetWithText(TextField, 'New password');
final _confirm = find.widgetWithText(TextField, 'Confirm new password');
final _change = find.widgetWithText(FilledButton, 'Change password');

void main() {
  test('the refused-link copy is the server\'s, verbatim', () {
    expect(kResetLinkInvalidMessage, 'This reset link has expired or was already used. Ask for a new one.');
  });

  testWidgets('shows the form: the shared copy, and both fields hide what is typed', (tester) async {
    await tester.pumpWidget(_app(MockAuthRepository(), token: 't'));

    expect(find.text('Choose a new password'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);
    expect(_change, findsOneWidget);
    expect(tester.widget<TextField>(_newPassword).obscureText, isTrue);
    expect(tester.widget<TextField>(_confirm).obscureText, isTrue);
    // Nothing is wrong before the first tap.
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(_errorText(tester, _newPassword), isNull);
    expect(_errorText(tester, _confirm), isNull);
  });

  testWidgets('a short password is caught before sending', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock, token: 't'));

    await _fill(tester, 'short');
    await tester.tap(_change);
    await tester.pump();

    expect(find.text(_tooShort), findsOneWidget);
    // On the first field; the two agree, so the second has nothing to say.
    expect(_errorText(tester, _newPassword), _tooShort);
    expect(_errorText(tester, _confirm), isNull);
    expect(mock.resetRequests, isEmpty);
    // Still the form, with what was typed.
    expect(_change, findsOneWidget);
    expect(_text(tester, _newPassword), 'short');
  });

  testWidgets('mismatched passwords are caught before sending', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock, token: 't'));

    await _fill(tester, 'newpass123', confirm: 'newpass124');
    await tester.tap(_change);
    await tester.pump();

    expect(find.text(_mismatch), findsOneWidget);
    // On the confirm field.
    expect(_errorText(tester, _confirm), _mismatch);
    expect(_errorText(tester, _newPassword), isNull);
    expect(mock.resetRequests, isEmpty);
  });

  testWidgets('both errors can show at once, and are cleared and checked again on the next tap', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock, token: 't'));

    await _fill(tester, 'short', confirm: 'other');
    await tester.tap(_change);
    await tester.pump();
    expect(_errorText(tester, _newPassword), _tooShort);
    expect(_errorText(tester, _confirm), _mismatch);
    expect(mock.resetRequests, isEmpty);

    // Fix the first field only: its error goes, the mismatch stays.
    await tester.enterText(_newPassword, 'newpass123');
    await tester.tap(_change);
    await tester.pump();
    expect(_errorText(tester, _newPassword), isNull);
    expect(_errorText(tester, _confirm), _mismatch);
    expect(mock.resetRequests, isEmpty);

    // Fix the second: now it is sent, and no error is left on the page.
    await tester.enterText(_confirm, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);
    expect(mock.resetRequests, hasLength(1));
    expect(find.text(_tooShort), findsNothing);
    expect(find.text(_mismatch), findsNothing);
    expect(find.text(_serverMessage), findsOneWidget);
  });

  testWidgets('the password is checked and sent as typed, spaces and all', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock, token: 't'));

    // Eight characters only because of the spaces: the server does not trim.
    await _fill(tester, '  abcd  ');
    await tester.tap(_change);
    await _pumpFrames(tester);

    expect(find.text(_tooShort), findsNothing);
    expect(mock.resetRequests.single, ('t', '  abcd  '));
  });

  testWidgets("sends exactly the link's token and the new password", (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock, token: 'aB3_-x'));

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    expect(mock.resetRequests.single, ('aB3_-x', 'newpass123'));
  });

  testWidgets('the token read from the address reaches the request untouched', (tester) async {
    // 43 characters of base64url, as the backend writes it, with both of its
    // non-alphanumerics.
    const token = 'aB3_-xYz0123456789ABCDEFGHIJKLMNOPQRSTUV_-W';
    expect(token.length, 43);
    final mock = MockAuthRepository();
    await _pumpRouter(tester, mock: mock, location: '/reset-password?token=$token');

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    expect(mock.resetRequests.single, (token, 'newpass123'));
  });

  testWidgets('success clears the session on this device and offers Log in', (tester) async {
    final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
    final mock = MockAuthRepository();
    final container = await _pumpRouter(tester, mock: mock, tokens: tokens);
    // Logged in, and still on the reset page rather than bounced to Home.
    expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
    expect(tokens.token, 'saved-jwt');
    expect(find.byType(ResetPasswordScreen), findsOneWidget);

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    // Every session of this account is dead server-side, so this device's goes too.
    expect(tokens.token, isNull);
    final auth = container.read(authControllerProvider);
    expect(auth.status, AuthStatus.unauthenticated);
    // A deliberate sign-out, not "your session has expired".
    expect(auth.validationMessage, isNull);

    // The page stays: not bounced to the login screen or Home.
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.byType(AuthScreen), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text(_serverMessage), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Log in'), findsOneWidget);
    // The form is gone: nothing to send again.
    expect(find.byType(TextField), findsNothing);
    expect(_change, findsNothing);
  });

  testWidgets('the done view waits until the old session is cleared', (tester) async {
    final gate = Completer<void>();
    final tokens = TokenStore(_SlowDeletePersistence('saved-jwt', gate));
    final mock = MockAuthRepository();
    await _pumpRouter(tester, mock: mock, tokens: tokens);

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    // The password changed, but the device is still being signed out: not done yet,
    // and the button stays off, so a second tap cannot send again.
    expect(mock.resetRequests, hasLength(1));
    expect(find.text(_serverMessage), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    gate.complete();
    await _pumpFrames(tester);
    expect(find.text(_serverMessage), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(mock.resetRequests, hasLength(1));
  });

  testWidgets('Log in after success opens the login screen, with no session-expired message', (tester) async {
    final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
    final container = await _pumpRouter(tester, tokens: tokens);
    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    final router = container.read(routerProvider);
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byType(ResetPasswordScreen), findsNothing);
    expect(router.state.uri.toString(), '/login');
    // `go`, not a push: nothing under the login screen to go back to.
    expect(router.canPop(), isFalse);
    expect(find.byType(AuthErrorBanner), findsNothing);
  });

  testWidgets("a refused link shows the server's message and Ask for a new link", (tester) async {
    const words = 'The library says this link is no good.';
    final mock = MockAuthRepository()..resetResult = () async => throw ResetLinkRefused(words);
    final container = await _pumpRouter(tester, mock: mock);

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    expect(mock.resetRequests, hasLength(1));
    expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text(words)), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Ask for a new link'), findsOneWidget);
    // The form is not offered again.
    expect(find.byType(TextField), findsNothing);
    expect(_change, findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Ask for a new link'));
    await tester.pumpAndSettle();

    final router = container.read(routerProvider);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.byType(ResetPasswordScreen), findsNothing);
    expect(router.state.uri.toString(), '/forgot-password');
    // `go`, not a push: nothing sits under the reset page.
    expect(router.canPop(), isFalse);
  });

  testWidgets('no token, or an empty one, shows the refused-link message at once and sends nothing', (tester) async {
    for (final token in <String?>[null, '']) {
      final mock = MockAuthRepository();
      await tester.pumpWidget(_app(mock, token: token));

      // The first frame already says so.
      expect(find.text(kResetLinkInvalidMessage), findsOneWidget, reason: 'token: $token');
      expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text(kResetLinkInvalidMessage)),
          findsOneWidget,
          reason: 'token: $token');
      expect(find.widgetWithText(FilledButton, 'Ask for a new link'), findsOneWidget, reason: 'token: $token');
      expect(find.byType(TextField), findsNothing, reason: 'token: $token');
      expect(_change, findsNothing, reason: 'token: $token');
      await tester.pump();
      expect(mock.resetRequests, isEmpty, reason: 'token: $token');
      expect(tester.takeException(), isNull, reason: 'token: $token');
    }
  });

  testWidgets('Change password is off while in flight', (tester) async {
    final gate = Completer<String>();
    final mock = MockAuthRepository()..resetResult = () => gate.future;
    await tester.pumpWidget(_app(mock, token: 't'));
    await _fill(tester, 'newpass123');

    final button = find.byType(FilledButton);
    // Two taps in one frame: the button has not been redrawn off yet, so the
    // screen itself has to refuse the second. Two requests would make the first
    // succeed and the second answer "already used" over it.
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(mock.resetRequests, hasLength(1));

    // Now redrawn: the button is off, and says so with a spinner.
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    expect(mock.resetRequests, hasLength(1));

    gate.complete(_serverMessage);
    await _pumpFrames(tester);
    expect(find.text(_serverMessage), findsOneWidget);
    expect(mock.resetRequests, hasLength(1));
  });

  testWidgets('a network failure keeps the form and shows the message', (tester) async {
    final mock = MockAuthRepository()..resetResult = () async => throw AuthException(_networkFailure);
    await tester.pumpWidget(_app(mock, token: 't'));

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    // The message, verbatim, in the shared error banner.
    expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text(_networkFailure)), findsOneWidget);
    // Still the form, with both passwords and a live button.
    expect(_text(tester, _newPassword), 'newpass123');
    expect(_text(tester, _confirm), 'newpass123');
    expect(tester.widget<FilledButton>(_change).onPressed, isNotNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Ask for a new link'), findsNothing);

    // Try again: it goes through, and the old message is gone.
    mock.resetResult = null;
    await tester.tap(_change);
    await _pumpFrames(tester);
    expect(mock.resetRequests, hasLength(2));
    expect(find.text(_networkFailure), findsNothing);
    expect(find.text(_serverMessage), findsOneWidget);
  });

  testWidgets("a server field error keeps the form and shows the server's words", (tester) async {
    // What the repository makes of a 400 that names a field: an AuthException.
    final mock = MockAuthRepository()..resetResult = () async => throw AuthException(_tooShort);
    await tester.pumpWidget(_app(mock, token: 't'));

    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await _pumpFrames(tester);

    expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text(_tooShort)), findsOneWidget);
    expect(_change, findsOneWidget);
    expect(_text(tester, _newPassword), 'newpass123');
  });

  testWidgets('an unexpected error does not leave Change password off', (tester) async {
    // Not an AuthException: for example a 200 with no `message`, which is a TypeError.
    final mock = MockAuthRepository()..resetResult = () async => throw StateError('the answer had no message');
    await tester.pumpWidget(_app(mock, token: 't'));
    await _fill(tester, 'newpass123');

    // The screen does not catch it (so it shows no invented copy, and the error
    // is still reported as any other would be). It reaches the zone as an
    // uncaught async error, which `takeException()` does not see, so the test
    // collects it here instead of failing on it.
    final uncaught = <Object>[];
    await runZonedGuarded(() async {
      await tester.tap(_change);
      // Not pumpAndSettle: if the button were stuck off, its spinner would
      // never settle, and this would hang instead of failing.
      await tester.pump();
      await tester.pump();
    }, (error, stack) => uncaught.add(error));
    expect(uncaught, [isA<StateError>()]);

    expect(mock.resetRequests, hasLength(1));
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    expect(_text(tester, _newPassword), 'newpass123');
  });

  testWidgets('a screen closed while the request is in flight still signs this device out when the answer arrives',
      (tester) async {
    final gate = Completer<String>();
    final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
    final mock = MockAuthRepository()..resetResult = () => gate.future;
    final container = ProviderContainer(overrides: mockRepositoryOverrides(auth: mock, tokens: tokens));
    addTearDown(container.dispose);
    await _pumpScreenIn(tester, container);
    // Start the session check, as the app does at launch, and let it finish.
    container.read(authControllerProvider);
    await _pumpFrames(tester);
    // A logged-in device.
    expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
    await _fill(tester, 'newpass123');
    await tester.tap(_change);
    await tester.pump();
    expect(mock.resetRequests, hasLength(1));

    // The student leaves before the server answers.
    await _pumpScreenOut(tester, container);
    gate.complete(_serverMessage);
    await _pumpFrames(tester);

    // No setState on a dead screen, and no use of its `ref`...
    expect(tester.takeException(), isNull);
    // ...but the password changed on the server, so this device's session is
    // dead there: it is signed out all the same, deliberately (no "expired" message).
    expect(tokens.token, isNull);
    final auth = container.read(authControllerProvider);
    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.validationMessage, isNull);
  });

  testWidgets('a refusal or a failure does not sign this device out, whether the screen is open or closed', (tester) async {
    for (final closed in [false, true]) {
      for (final failure in <Object>[ResetLinkRefused('refused'), AuthException(_networkFailure)]) {
        final gate = Completer<String>();
        final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
        final mock = MockAuthRepository()..resetResult = () => gate.future;
        final container = ProviderContainer(overrides: mockRepositoryOverrides(auth: mock, tokens: tokens));
        addTearDown(container.dispose);
        final reason = 'closed: $closed, ${failure.runtimeType}';
        await _pumpScreenIn(tester, container);
        container.read(authControllerProvider);
        await _pumpFrames(tester);
        expect(container.read(authControllerProvider).status, AuthStatus.authenticated, reason: reason);
        await _fill(tester, 'newpass123');
        await tester.tap(_change);
        await tester.pump();
        expect(mock.resetRequests, hasLength(1), reason: reason);

        if (closed) await _pumpScreenOut(tester, container);
        gate.completeError(failure);
        await _pumpFrames(tester);

        expect(tester.takeException(), isNull, reason: reason);
        expect(tokens.token, 'saved-jwt', reason: reason);
        expect(container.read(authControllerProvider).status, AuthStatus.authenticated, reason: reason);
        // Leave nothing mounted for the next round.
        await _pumpScreenOut(tester, container);
      }
    }
  });

  testWidgets('fits 320 dp at 2.0 text, light and dark', (tester) async {
    _size(tester, 320, 640);
    for (final brightness in Brightness.values) {
      final mock = MockAuthRepository();
      await tester.pumpWidget(_app(mock, token: 't', textScale: 2, brightness: brightness));
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull, reason: '$brightness form');

      // Both field errors at once.
      await _fill(tester, 'short', confirm: 'other');
      await _tapVisible(tester, _change);
      expect(find.text(_tooShort), findsOneWidget, reason: '$brightness');
      expect(find.text(_mismatch), findsOneWidget, reason: '$brightness');
      expect(tester.takeException(), isNull, reason: '$brightness field errors');

      // A failure's banner, above the form.
      mock.resetResult = () async => throw AuthException(_networkFailure);
      await _fill(tester, 'newpass123');
      await _tapVisible(tester, _change);
      expect(find.textContaining('Could not reach the server'), findsOneWidget, reason: '$brightness');
      expect(tester.takeException(), isNull, reason: '$brightness failure');

      // The done view, with the server's long message.
      mock.resetResult = null;
      await _tapVisible(tester, _change);
      expect(find.text(_serverMessage), findsOneWidget, reason: '$brightness');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Log in'), tap: false);
      expect(tester.takeException(), isNull, reason: '$brightness done');

      // The refused view, with the long refused-link message.
      await tester.pumpWidget(_app(MockAuthRepository(), token: null, textScale: 2, brightness: brightness));
      await _pumpFrames(tester);
      expect(find.text(kResetLinkInvalidMessage), findsOneWidget, reason: '$brightness');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Ask for a new link'), tap: false);
      expect(tester.takeException(), isNull, reason: '$brightness refused');
    }
  });
}

/// The screen on its own (no router), over a fresh logged-out scope.
Widget _app(
  MockAuthRepository mock, {
  required String? token,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) =>
    ProviderScope(
      // A fresh scope each time, so a second pump starts from the form again.
      key: UniqueKey(),
      overrides: mockRepositoryOverrides(auth: mock),
      child: MaterialApp(
        theme: buildSmartLibTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: ResetPasswordScreen(token: token),
      ),
    );

/// The real router, opened on [location] the way a link opens the web app, and
/// settled (nothing on a reset page animates for ever).
Future<ProviderContainer> _pumpRouter(
  WidgetTester tester, {
  MockAuthRepository? mock,
  TokenStore? tokens,
  String location = '/reset-password?token=t',
}) async {
  tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  final container = ProviderContainer(overrides: mockRepositoryOverrides(auth: mock, tokens: tokens));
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

/// The screen alone (no router) over [container], for a test that closes it again.
Future<void> _pumpScreenIn(WidgetTester tester, ProviderContainer container) => tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildSmartLibTheme(), home: const ResetPasswordScreen(token: 't')),
    ));

/// Replaces whatever [_pumpScreenIn] showed with nothing, which disposes the screen.
Future<void> _pumpScreenOut(WidgetTester tester, ProviderContainer container) => tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildSmartLibTheme(), home: const SizedBox()),
    ));

/// A token store whose `clear()` waits for [gate] before it finishes, so a test
/// can look at the screen while the device is still being signed out.
class _SlowDeletePersistence extends InMemoryTokenPersistence {
  _SlowDeletePersistence(String super.stored, this.gate);

  final Completer<void> gate;

  @override
  Future<void> delete() async {
    await gate.future;
    await super.delete();
  }
}

/// Types [password] in the first field and [confirm] (the same, unless given) in the second.
Future<void> _fill(WidgetTester tester, String password, {String? confirm}) async {
  await tester.enterText(_newPassword, password);
  await tester.enterText(_confirm, confirm ?? password);
}

/// What is typed in the field [finder] finds.
String _text(WidgetTester tester, Finder finder) => tester.widget<TextField>(finder).controller!.text;

/// The error text under the field [finder] finds, if any.
String? _errorText(WidgetTester tester, Finder finder) => tester.widget<TextField>(finder).decoration!.errorText;

/// Lets the request, the sign-out and the redraw that follows them run. A few
/// plain pumps, never `pumpAndSettle`: a spinner stuck on would hang it.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

/// Scrolls [finder] into view (at 2.0 text the form is taller than the window)
/// and, unless [tap] is false, taps it and lets the answer land.
Future<void> _tapVisible(WidgetTester tester, Finder finder, {bool tap = true}) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  if (!tap) return;
  await tester.tap(finder);
  await _pumpFrames(tester);
}

/// Sets the window to [width] x [height] logical pixels for this test.
void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
