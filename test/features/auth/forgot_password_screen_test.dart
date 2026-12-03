import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_layout.dart';
import 'package:smartlib_frontend/features/auth/auth_repository.dart';
import 'package:smartlib_frontend/features/auth/forgot_password_screen.dart';
import '../../support/mock_overrides.dart';

/// What the mock answers when a test sets no result: the server's forgot copy.
const _serverMessage =
    "If an account uses that email, we've sent it a link to reset the password. The link works for 30 minutes.";

void main() {
  testWidgets('starts with the email it was given', (tester) async {
    await tester.pumpWidget(_app(MockAuthRepository(), initialEmail: 'a@thapar.edu'));

    expect(_field(tester).text, 'a@thapar.edu');
    // The shared client copy, verbatim.
    expect(find.text('Reset your password'), findsOneWidget);
    expect(
        find.text("Enter the email you log in with, and we'll send you a link to choose a new password."),
        findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Send link'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Back to log in'), findsOneWidget);
  });

  testWidgets('starts empty when it was given no email', (tester) async {
    await tester.pumpWidget(_app(MockAuthRepository()));

    expect(_field(tester).text, '');
  });

  testWidgets("sends the trimmed email and shows the server's message with Back to log in", (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock));

    await tester.enterText(find.byType(TextField), '  a@thapar.edu  ');
    await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
    await tester.pumpAndSettle();

    expect(mock.forgotRequests, ['a@thapar.edu']);
    expect(find.text(_serverMessage), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Back to log in'), findsOneWidget);
    // The form is replaced, not kept beside the message: nothing to send again.
    expect(find.text('Send link'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    // The one Back to log in is the button, not a second text button.
    expect(find.text('Back to log in'), findsOneWidget);
  });

  testWidgets('an empty email says so and sends nothing', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock));

    await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsOneWidget);
    expect(mock.forgotRequests, isEmpty);
    // Still the form, ready for an email.
    expect(find.widgetWithText(FilledButton, 'Send link'), findsOneWidget);
  });

  testWidgets('a whitespace-only email counts as empty', (tester) async {
    final mock = MockAuthRepository();
    await tester.pumpWidget(_app(mock));

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(mock.forgotRequests, isEmpty);
  });

  testWidgets('Send link is off while the request is in flight', (tester) async {
    final gate = Completer<String>();
    final mock = MockAuthRepository()..requestResult = () => gate.future;
    await tester.pumpWidget(_app(mock, initialEmail: 'a@thapar.edu'));

    final button = find.byType(FilledButton);
    // Two taps in one frame: the button has not been redrawn off yet, so the
    // screen itself has to refuse the second.
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(mock.forgotRequests, hasLength(1));

    // Now redrawn: the button is off, and says so with a spinner.
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    expect(mock.forgotRequests, hasLength(1));

    gate.complete(_serverMessage);
    await tester.pumpAndSettle();
    expect(find.text(_serverMessage), findsOneWidget);
    expect(mock.forgotRequests, hasLength(1));
  });

  testWidgets('a failure shows its message and lets the student try again', (tester) async {
    const failure = 'Could not reach the server. Check your connection and try again.';
    final mock = MockAuthRepository()..requestResult = () async => throw AuthException(failure);
    await tester.pumpWidget(_app(mock, initialEmail: 'a@thapar.edu'));

    await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
    await tester.pumpAndSettle();

    // The server's message, verbatim, in the login screen's error banner.
    expect(find.text(failure), findsOneWidget);
    expect(find.descendant(of: find.byType(AuthErrorBanner), matching: find.text(failure)), findsOneWidget);
    final scheme = buildSmartLibTheme().colorScheme;
    final box = tester.widget<Container>(find.ancestor(of: find.text(failure), matching: find.byType(Container)).first);
    expect((box.decoration! as BoxDecoration).color, scheme.errorContainer);
    expect(tester.widget<Text>(find.text(failure)).style!.color, scheme.onErrorContainer);

    // Still the form, with the typed email and a live button.
    expect(_field(tester).text, 'a@thapar.edu');
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Try again: it goes through, and the old message is gone.
    mock.requestResult = null;
    await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
    await tester.pumpAndSettle();
    expect(mock.forgotRequests, ['a@thapar.edu', 'a@thapar.edu']);
    expect(find.text(failure), findsNothing);
    expect(find.text(_serverMessage), findsOneWidget);
  });

  testWidgets('an unexpected error does not leave Send off', (tester) async {
    // Not an AuthException: for example a 200 with no `message`, which is a TypeError.
    final mock = MockAuthRepository()..requestResult = () async => throw StateError('the answer had no message');
    await tester.pumpWidget(_app(mock, initialEmail: 'a@thapar.edu'));

    // The screen does not catch it (so it shows no invented copy, and the error
    // is still reported as any other would be). It reaches the zone as an
    // uncaught async error, which `takeException()` does not see, so the test
    // collects it here instead of failing on it.
    final uncaught = <Object>[];
    await runZonedGuarded(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
      // Not pumpAndSettle: if the button were stuck off, its spinner would
      // never settle, and this would hang instead of failing.
      await tester.pump();
      await tester.pump();
    }, (error, stack) => uncaught.add(error));
    expect(uncaught, [isA<StateError>()]);

    expect(mock.forgotRequests, hasLength(1));
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    expect(_field(tester).text, 'a@thapar.edu');
  });

  testWidgets('fits 320 dp at 2.0 text, light and dark', (tester) async {
    _size(tester, 320, 640);
    for (final brightness in Brightness.values) {
      final mock = MockAuthRepository();
      await tester.pumpWidget(_app(mock, initialEmail: 'a@thapar.edu', textScale: 2, brightness: brightness));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$brightness form');

      // The empty-email banner.
      await tester.enterText(find.byType(TextField), '');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email.'), findsOneWidget, reason: '$brightness');
      expect(tester.takeException(), isNull, reason: '$brightness empty');

      // A failure's banner.
      mock.requestResult = () async =>
          throw AuthException('Could not reach the server. Check your connection and try again.');
      await tester.enterText(find.byType(TextField), 'a@thapar.edu');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not reach the server'), findsOneWidget, reason: '$brightness');
      expect(tester.takeException(), isNull, reason: '$brightness failure');

      // The sent view, with the server's long message.
      mock.requestResult = null;
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();
      expect(find.text(_serverMessage), findsOneWidget, reason: '$brightness');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Back to log in'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$brightness sent');
    }
  });
}

Widget _app(
  MockAuthRepository mock, {
  String initialEmail = '',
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
        home: ForgotPasswordScreen(initialEmail: initialEmail),
      ),
    );

/// The text controller of the screen's one field.
TextEditingController _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!;

/// Taps [finder] after scrolling it into view: at 2.0 text the form is taller
/// than the window.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

/// Sets the window to [width] x [height] logical pixels for this test.
void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
