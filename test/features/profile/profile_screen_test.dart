// test/features/profile/profile_screen_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/theme/smartlib_tokens.dart';
import 'package:smartlib_frontend/core/theme/theme_mode.dart';
import 'package:smartlib_frontend/core/ui/confirm_dialog.dart';
import 'package:smartlib_frontend/features/auth/auth_controller.dart';
import 'package:smartlib_frontend/features/profile/profile_repository.dart';
import 'package:smartlib_frontend/features/profile/profile_screen.dart';
import 'package:smartlib_frontend/main.dart';
import 'package:smartlib_frontend/models/app_user.dart';
import 'package:smartlib_frontend/models/profile_reliability.dart';
import 'package:smartlib_frontend/widgets/reliability_ring.dart';
import '../../support/fake_token_store.dart';
import '../../support/mock_overrides.dart';

class _LoggedInAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
        status: AuthStatus.authenticated,
        user: AppUser(
          id: 'u1',
          name: 'Aditi Sharma',
          email: 'aditi.sharma@thapar.edu',
          roll: '1024160143',
        ),
      );
}

void main() {
  testWidgets('shows the reliability tier, note, and name for the logged-in user', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_LoggedInAuthController.new),
        ...mockRepositoryOverrides(),
      ],
      child: MaterialApp(theme: buildSmartLibTheme(), home: const ProfileScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Aditi Sharma'), findsOneWidget);
    expect(find.text('Building back up'), findsOneWidget);
  });

  testWidgets('"How reliability works" opens the info dialog with the exact copy', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_LoggedInAuthController.new),
        ...mockRepositoryOverrides(),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              ProfileScreen(),
              ConfirmDialogHost(),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How reliability works'));
    await tester.pumpAndSettle();
    expect(find.text('How reliability works'), findsWidgets);
    expect(find.textContaining("It's never"), findsOneWidget);
  });

  testWidgets('Appearance offers System, Light and Dark; choosing Dark switches the whole app', (tester) async {
    // The whole app, logged in through a saved session, as in app_router_test.
    final tokens = TokenStore(InMemoryTokenPersistence('saved-jwt'));
    final container = ProviderContainer(overrides: mockRepositoryOverrides(tokens: tokens));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SmartLibApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/profile');
    await tester.pumpAndSettle();

    // Scroll to the row first, so the checks below do not depend on how tall the
    // reliability card above it is.
    await tester.ensureVisible(find.text('Dark', skipOffstage: false));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    SegmentedButton<ThemeMode> chooser() => tester.widget(find.byType(SegmentedButton<ThemeMode>));
    expect(chooser().selected, {ThemeMode.system});
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.system);

    // On the 800 x 600 phone layout the row sits below the fold, under the tab bar.
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(chooser().selected, {ThemeMode.dark});
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);
    // 'Profile' is also the tab's label, so look at the one in the app bar.
    final title = find.descendant(of: find.byType(AppBar), matching: find.text('Profile'));
    expect(Theme.of(tester.element(title)).brightness, Brightness.dark);

    // Home starts the bookings grace-period timer; dispose inside the test body so it is
    // cancelled before the binding checks for pending timers (as app_router_test does).
    container.dispose();
  });

  group('the restyled profile', () {
    testWidgets('activity dots use success for on-time and outline for missed', (tester) async {
      _size(tester, 800, 1400);
      final container = _container();
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(_profileApp(container, brightness: brightness));
        await tester.pumpAndSettle();

        // The mock account's history, in order: ok, ok, miss, ok.
        final tokens = brightness == Brightness.dark ? SmartLibTokens.dark : SmartLibTokens.light;
        final outline = buildSmartLibTheme(brightness).colorScheme.outline;
        Color? dot(int i) {
          final container = tester.widget<Container>(find.byKey(ValueKey('activityDot$i')));
          return (container.decoration! as BoxDecoration).color;
        }

        expect(find.byKey(const ValueKey('activityDot4')), findsNothing, reason: '$brightness');
        expect([for (var i = 0; i < 4; i++) dot(i)], [tokens.success, tokens.success, outline, tokens.success],
            reason: '$brightness');
      }
    });

    testWidgets('Log out is an OutlinedButton in the error colour', (tester) async {
      _size(tester, 800, 1400);
      final container = _container();
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(_profileApp(container, brightness: brightness));
        await tester.pumpAndSettle();

        final scheme = buildSmartLibTheme(brightness).colorScheme;
        final logOut = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Log out'));
        expect(logOut.style!.foregroundColor!.resolve({}), scheme.error, reason: '$brightness');
        expect(logOut.style!.side!.resolve({})!.color, scheme.error.withValues(alpha: 0.4), reason: '$brightness');
      }
    });

    testWidgets('Log out appears only once the profile has loaded', (tester) async {
      _size(tester, 800, 1400);
      Finder logOut() => find.widgetWithText(OutlinedButton, 'Log out');

      // Still loading.
      final loading = Completer<ProfileReliability>();
      final loadingContainer = _container(profile: _PendingProfile(loading.future));
      await tester.pumpWidget(_profileApp(loadingContainer));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Log out'), findsNothing);
      // Each phase's container is disposed inside the test body, before the binding
      // checks for pending timers (an auto-disposed provider schedules one).
      await tester.pumpWidget(const SizedBox());
      loadingContainer.dispose();

      // A failed load.
      final failedContainer = _container(profile: _FailingProfile());
      await tester.pumpWidget(_profileApp(failedContainer));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load your profile"), findsOneWidget);
      expect(find.text('Log out'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      failedContainer.dispose();

      // Loaded: the one button.
      final loadedContainer = _container();
      await tester.pumpWidget(_profileApp(loadedContainer));
      await tester.pumpAndSettle();
      expect(logOut(), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      loadedContainer.dispose();
    });

    testWidgets('the header has a 64 dp primaryContainer avatar, the name in titleLarge and the roll line in bodySmall',
        (tester) async {
      _size(tester, 800, 1400);
      final container = _container();
      await tester.pumpWidget(_profileApp(container));
      await tester.pumpAndSettle();

      // The theme as the screen sees it (MaterialApp localises the text theme).
      final theme = Theme.of(tester.element(find.byType(ProfileScreen)));
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(tester.getSize(find.byType(CircleAvatar)), const Size(64, 64));
      expect(avatar.backgroundColor, theme.colorScheme.primaryContainer);
      expect(avatar.foregroundColor, theme.colorScheme.onPrimaryContainer);
      expect(find.text('AS'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Aditi Sharma')).style, theme.textTheme.titleLarge);
      expect(tester.widget<Text>(find.text('1024160143 · aditi.sharma@thapar.edu')).style, theme.textTheme.bodySmall);
    });

    testWidgets('the ring, Recent activity and How reliability works sit in one Card', (tester) async {
      _size(tester, 800, 1400);
      final container = _container();
      await tester.pumpWidget(_profileApp(container));
      await tester.pumpAndSettle();

      final card = find.ancestor(of: find.byType(ReliabilityRing), matching: find.byType(Card));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Recent activity')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.widgetWithText(TextButton, 'How reliability works')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byKey(const ValueKey('activityDot0'))), findsOneWidget);
    });

    testWidgets('the Appearance switch is available even when the profile fails to load', (tester) async {
      _size(tester, 800, 1400);
      final container = _container(profile: _FailingProfile());
      await tester.pumpWidget(_profileApp(container));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load your profile"), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(find.text("Couldn't load your profile"), findsOneWidget);
    });

    testWidgets('the Appearance switch is available while the profile is still loading', (tester) async {
      _size(tester, 800, 1400);
      final loading = Completer<ProfileReliability>();
      final container = _container(profile: _PendingProfile(loading.future));
      await tester.pumpWidget(_profileApp(container));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      await tester.tap(find.text('Light'));
      await tester.pump();
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    testWidgets('the Appearance labels stay on one line, and nothing overflows, at 320 px and at 360 px with 2.0 text',
        (tester) async {
      final container = _container();
      for (final width in [320.0, 360.0]) {
        // Tall, so the list builds every row.
        _size(tester, width, 4000);
        await tester.pumpWidget(_profileApp(container, textScale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$width px');

        for (final label in ['System', 'Light', 'Dark']) {
          final text = find.text(label);
          // One line: the label shrinks to its segment instead of wrapping mid-word.
          expect(_lineCount(tester, text), 1, reason: '$label at $width px');
          final segment = find.ancestor(of: text, matching: find.byType(TextButton));
          final label0 = tester.getRect(text);
          final segment0 = tester.getRect(segment);
          expect(segment0.contains(label0.topLeft) && segment0.contains(label0.bottomRight), isTrue,
              reason: '$label ($label0) sits inside its segment ($segment0) at $width px');
        }
        // The rest of the page: the card, the dots and the button all lay out.
        expect(find.text('Building back up'), findsOneWidget);
        expect(find.text('Log out'), findsOneWidget);
      }
    });

    testWidgets('a dark 320 px profile with 2.0 text lays out without an exception', (tester) async {
      _size(tester, 320, 4000);
      final container = _container();
      await tester.pumpWidget(_profileApp(container, brightness: Brightness.dark, textScale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

class _FailingProfile implements ProfileRepository {
  @override
  Future<ProfileReliability> reliability() async => throw StateError('offline');
}

/// A profile that has not answered yet.
class _PendingProfile implements ProfileRepository {
  _PendingProfile(this._answer);
  final Future<ProfileReliability> _answer;

  @override
  Future<ProfileReliability> reliability() => _answer;
}

/// A container for the signed-in demo student, with the mocks (and an in-memory
/// theme store) from `mockRepositoryOverrides`.
ProviderContainer _container({ProfileRepository? profile}) {
  final container = ProviderContainer(overrides: [
    authControllerProvider.overrideWith(_LoggedInAuthController.new),
    ...mockRepositoryOverrides(profile: profile),
  ]);
  addTearDown(container.dispose);
  return container;
}

Widget _profileApp(ProviderContainer container, {Brightness brightness = Brightness.light, double textScale = 1}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: buildSmartLibTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const ProfileScreen(),
    ),
  );
}

/// How many lines the text found by [text] is laid out on.
int _lineCount(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: paragraph.text.toPlainText().length),
  );
  return {for (final box in boxes) box.top.round()}.length;
}

/// Sets the window to [width] x [height] logical pixels for this test.
void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
