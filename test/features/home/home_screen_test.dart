// test/features/home/home_screen_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_controller.dart';
import 'package:smartlib_frontend/features/bookings/booking_repository.dart';
import 'package:smartlib_frontend/features/home/home_screen.dart';
import 'package:smartlib_frontend/models/app_user.dart';
import 'package:smartlib_frontend/models/resource_booking.dart';
import 'package:smartlib_frontend/widgets/book_cover.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import 'package:smartlib_frontend/widgets/pressable.dart';
import '../../support/mock_overrides.dart';

/// The mock, with exactly these bookings.
class _Bookings extends MockBookingRepository {
  _Bookings(this._list);
  final List<ResourceBooking> _list;

  @override
  Future<List<ResourceBooking>> myBookings() async => List.of(_list);
}

ResourceBooking _room(String id, String name, BookingStatus status) {
  final start = DateTime.now().add(const Duration(hours: 20));
  return ResourceBooking(
      id: id, resourceName: name, type: ResourceType.room, startTime: start,
      endTime: start.add(const Duration(hours: 1)), status: status);
}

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
  testWidgets('shows the returning-user greeting and both quick-glance sections', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_LoggedInAuthController.new),
        ...mockRepositoryOverrides(),
      ],
      child: MaterialApp(theme: buildSmartLibTheme(), home: const HomeScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Aditi'), findsOneWidget);
    expect(find.text('Active loans'), findsOneWidget);
    expect(find.text('Upcoming bookings'), findsOneWidget);
  });

  testWidgets('Upcoming bookings skips a declined room request and shows the confirmed booking', (tester) async {
    final seatStart = DateTime.now().add(const Duration(hours: 22));
    final bookings = _Bookings([
      _room('bk-d', 'Group Room 201', BookingStatus.declined),
      ResourceBooking(
          id: 'bk-s', resourceName: 'Reading Room A · Desk 4', type: ResourceType.seat, startTime: seatStart,
          endTime: seatStart.add(const Duration(hours: 2)), status: BookingStatus.upcomingFar),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(bookings: bookings),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const HomeScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Reading Room A · Desk 4'), findsOneWidget);
    expect(find.text('Group Room 201'), findsNothing);
  });

  testWidgets('with only room requests that are not confirmed, Upcoming bookings says there are none yet', (tester) async {
    final bookings = _Bookings([
      _room('bk-r', 'Group Room 201', BookingStatus.requested),
      _room('bk-d', 'Group Room 202', BookingStatus.declined),
      _room('bk-e', 'Group Room 203', BookingStatus.expired),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(bookings: bookings),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const HomeScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('No bookings yet — reserve a seat or room to get started.'), findsOneWidget);
    expect(find.textContaining('Group Room'), findsNothing);
  });

  testWidgets('the three quick actions are buttons for screen readers and still open Search, My Loans and Bookings',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final router = _router();
    await tester.pumpWidget(_homeApp(router));
    await tester.pumpAndSettle();

    // Each quick action's label, as Home draws it.
    Finder onHome(String label) => find.descendant(of: find.byType(HomeScreen), matching: find.text(label));
    // A Pressable's ink sits over its face, so the tap goes to the Pressable.
    Finder tile(String label) => find.ancestor(of: onHome(label), matching: find.byType(Pressable)).first;

    const actions = {'Search': '/search', 'My Loans': '/loans', 'Bookings': '/bookings'};
    for (final MapEntry(key: label, value: path) in actions.entries) {
      expect(tester.getSemantics(onHome(label).first), isSemantics(isButton: true, label: label), reason: label);
      await tester.tap(tile(label));
      await tester.pumpAndSettle();
      expect(find.text('route:$path'), findsOneWidget, reason: label);
      router.go('/home');
      await tester.pumpAndSettle();
    }
    semantics.dispose();
  });

  testWidgets('the avatar is a Profile button that opens the profile', (tester) async {
    final semantics = tester.ensureSemantics();
    final router = _router();
    await tester.pumpWidget(_homeApp(router));
    await tester.pumpAndSettle();

    final scheme = Theme.of(tester.element(find.byType(HomeScreen))).colorScheme;
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundColor, scheme.primaryContainer);
    expect(avatar.foregroundColor, scheme.onPrimaryContainer);
    expect(tester.getSize(find.byType(CircleAvatar)), const Size(40, 40));
    // A screen-reader label only: the avatar shows initials, no word "Profile".
    expect(find.text('AS'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
    expect(tester.getSemantics(find.byType(CircleAvatar)), isSemantics(isButton: true, label: 'Profile'));
    // A touch target of at least 48 x 48 around the 40 dp avatar.
    final pressable = find.ancestor(of: find.byType(CircleAvatar), matching: find.byType(Pressable)).first;
    final target = tester.getSize(pressable);
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));

    await tester.tap(pressable);
    await tester.pumpAndSettle();
    expect(find.text('route:/profile'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('each See all keeps its own destination', (tester) async {
    final router = _router();
    await tester.pumpWidget(_homeApp(router));
    await tester.pumpAndSettle();

    final seeAll = find.widgetWithText(TextButton, 'See all');
    expect(seeAll, findsNWidgets(3));
    for (final (i, path) in ['/loans', '/bookings', '/recommendations'].indexed) {
      await tester.ensureVisible(seeAll.at(i));
      await tester.tap(seeAll.at(i));
      await tester.pumpAndSettle();
      expect(find.text('route:$path'), findsOneWidget, reason: path);
      // /recommendations is pushed on top of Home, the other two replace it.
      if (path == '/recommendations') {
        router.pop();
      } else {
        router.go('/home');
      }
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the loan card has a 40 x 56 cover and the recommendations are 104 x 140 covers that fade in once',
      (tester) async {
    // Tall, so the lazy list builds the recommendations at the bottom too.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_homeApp(_router()));
    await tester.pumpAndSettle();

    Finder cover(double w, double h) => find.byWidgetPredicate((x) => x is BookCover && x.width == w && x.height == h);
    expect(cover(40, 56), findsOneWidget);
    expect(tester.getSize(cover(40, 56)), const Size(40, 56));
    expect(cover(104, 140), findsWidgets);
    expect(tester.getSize(cover(104, 140).first), const Size(104, 140));
    expect(find.ancestor(of: cover(104, 140).first, matching: find.byType(FadeInOnce)), findsOneWidget);
  });

  testWidgets('the recommendations caption sits with its heading: 4 dp under it, and nearer to it than to the covers',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_homeApp(_router()));
    await tester.pumpAndSettle();

    final header = find.ancestor(of: find.text('Recommended for you'), matching: find.byType(SectionHeader));
    final caption = find.descendant(of: header, matching: find.byWidgetPredicate((w) => w is Text && w.data != 'Recommended for you' && w.data != 'See all'));
    expect(caption, findsOneWidget, reason: 'the caption is part of the heading');
    final title = tester.getRect(find.text('Recommended for you'));
    final captionRect = tester.getRect(caption);
    final covers = tester.getRect(find.byWidgetPredicate((x) => x is BookCover && x.width == 104).first);
    expect(captionRect.top - title.bottom, 4);
    // At least the header's 12; a little more here, where the 48 dp See all button
    // sets the row's height and the title block is centred against it.
    expect(covers.top - captionRect.bottom, greaterThanOrEqualTo(12));
    // Lined up with the title text, not with the icon before it.
    expect(captionRect.left, title.left);
  });

  testWidgets('Home at 360 px wide with 2.0 text renders without overflow', (tester) async {
    // Tall, so the list builds every section, the recommendations included.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 4000);
    addTearDown(tester.view.reset);
    final seatStart = DateTime.now().add(const Duration(hours: 22));
    final bookings = _Bookings([
      ResourceBooking(
          id: 'bk-s', resourceName: 'Reading Room A · Desk 4', type: ResourceType.seat, startTime: seatStart,
          endTime: seatStart.add(const Duration(hours: 2)), status: BookingStatus.upcomingFar),
    ]);
    await tester.pumpWidget(_homeApp(_router(), bookings: bookings, textScale: 2));
    await tester.pumpAndSettle();

    expect(find.text('Recommended for you'), findsOneWidget);
    expect(find.text('Reading Room A · Desk 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// A router with Home and a marker page for every place Home links to.
GoRouter _router() => GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        for (final path in ['/search', '/loans', '/bookings', '/profile', '/recommendations'])
          GoRoute(path: path, builder: (_, __) => Scaffold(body: Text('route:$path'))),
      ],
    );

Widget _homeApp(GoRouter router, {BookingRepository? bookings, double textScale = 1}) => ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_LoggedInAuthController.new),
        ...mockRepositoryOverrides(bookings: bookings),
      ],
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
