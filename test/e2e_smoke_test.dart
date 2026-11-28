// test/e2e_smoke_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/router/app_router.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/widgets/pressable.dart';
import 'support/mock_overrides.dart';

void main() {
  testWidgets('login, request a book, recover from a booking conflict, see the booking land', (tester) async {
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

    // Log in as the seeded demo account.
    await tester.enterText(find.byType(TextField).first, 'aditi.sharma@thapar.edu');
    await tester.enterText(find.byType(TextField).at(1), 'anything');
    await tester.tap(find.text('Log in').last);
    await tester.pumpAndSettle();

    // Home -> Search -> open a book that's currently available -> request it.
    await tester.tap(find.widgetWithText(Pressable, 'Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Atomic Habits');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Pressable, 'Atomic Habits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Requested — waiting for a librarian'), findsOneWidget);

    // Loans lists it under Requests.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loans').first);
    await tester.pumpAndSettle();
    expect(find.text('Atomic Habits'), findsOneWidget);
    expect(find.textContaining('Waiting for a librarian'), findsOneWidget);

    // Start a new booking, pick the scripted conflict slot, confirm.
    await tester.tap(find.text('Bookings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dateChip-1'))); // the scripted conflict is tomorrow
    await tester.pumpAndSettle();
    // Time first, then the desk: 5:00 PM, then Desk 12 (s1) on Reading Room A's map.
    // Both may sit outside the view (the time strip and the page scroll), so bring
    // each into view before tapping it.
    for (final key in ['timeChip-5:00 PM', 'desk-s1']) {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm booking'));
    await tester.pumpAndSettle();

    // The conflict-recovery screen appears — pick the first alternative and confirm again.
    expect(find.text('That slot was just taken'), findsOneWidget);
    await tester.tap(find.text('Reading Room A · Desk 12').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm booking'));
    await tester.pumpAndSettle();
    expect(find.text('Booked'), findsOneWidget);

    // Back in My Bookings, the new booking is there.
    await tester.tap(find.text('View My Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('Reading Room A · Desk 12'), findsOneWidget);

    container.dispose();
  });
}
