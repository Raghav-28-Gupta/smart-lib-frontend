// test/core/ui/action_panel_test.dart
//
// The six pop-up panels open as bottom sheets below 840 dp and as centred dialogs
// from 840 dp up, through `showActionPanel` and `ActionPanel`. Their words, buttons
// and rules are the dialogs' own and are covered with each screen; this file covers
// what the sheet changes: where the panel stands, how it closes, the keyboard, large
// text, and the light impact on the primary actions.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/ui/action_panel.dart';
import 'package:smartlib_frontend/core/ui/confirm_dialog.dart';
import 'package:smartlib_frontend/core/ui/toast_overlay.dart';
import 'package:smartlib_frontend/core/ui/ui_controller.dart';
import 'package:smartlib_frontend/features/bookings/booking_repository.dart';
import 'package:smartlib_frontend/features/bookings/bookings_screen.dart';
import 'package:smartlib_frontend/features/fines/fine_repository.dart';
import 'package:smartlib_frontend/features/fines/fines_section.dart';
import 'package:smartlib_frontend/models/fine.dart';
import 'package:smartlib_frontend/models/resource_booking.dart';
import '../../support/mock_overrides.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// The dialog host as the tab shell mounts it, with the toast layer at the root.
/// Returns the container, to drive and read the UiController.
Future<ProviderContainer> _pumpHost(WidgetTester tester) async {
  await tester.pumpWidget(ProviderScope(
    overrides: mockRepositoryOverrides(),
    child: MaterialApp(
      theme: buildSmartLibTheme(),
      builder: withToasts,
      home: const Scaffold(body: ConfirmDialogHost()),
    ),
  ));
  return ProviderScope.containerOf(tester.element(find.byType(ConfirmDialogHost)));
}

Fine _fine(String id) => Fine(
      id: id, reason: FineReason.overdue, item: 'Operating System Concepts', amount: 30, originalAmount: 30,
      status: FineStatus.outstanding, date: DateTime.now().subtract(const Duration(days: 2)),
    );

/// The Fines section with one disputable fine, under the app theme and the toast layer.
Future<MockFineRepository> _pumpFines(WidgetTester tester) async {
  final repo = MockFineRepository(fines: [_fine('f1')]);
  await tester.pumpWidget(ProviderScope(
    overrides: mockRepositoryOverrides(fines: repo),
    child: MaterialApp(
      theme: buildSmartLibTheme(),
      builder: withToasts,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(16), child: FinesSection())),
    ),
  ));
  await tester.pumpAndSettle();
  return repo;
}

final _sheet = find.byType(BottomSheet);
final _panel = find.byType(ActionPanel);
Finder _inPanel(Finder what) => find.descendant(of: _panel, matching: what);
final _sendButton = find.widgetWithText(FilledButton, 'Send');

bool _enabled(WidgetTester tester, Finder button) => tester.widget<ButtonStyleButton>(button).onPressed != null;

/// The light impacts sent to the platform, recorded until the test ends.
List<MethodCall> _recordLightImpacts(WidgetTester tester) {
  final impacts = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate' && call.arguments == 'HapticFeedbackType.lightImpact') impacts.add(call);
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return impacts;
}

// The toast stays up for 2.4 s; let it go so no timer outlives the test.
Future<void> _letToastGo(WidgetTester tester) => tester.pump(const Duration(seconds: 3));

void main() {
  testWidgets('below 840 px a panel opens as a bottom sheet with a drag handle', (tester) async {
    final container = await _pumpHost(tester); // the default 800 x 600 window: the phone layout
    container.read(uiControllerProvider.notifier).askCancelBooking('b1');
    await tester.pumpAndSettle();

    expect(_sheet, findsOneWidget);
    expect(tester.widget<BottomSheet>(_sheet).showDragHandle, isTrue);
    expect(_panel, findsOneWidget);
    expect(find.descendant(of: _sheet, matching: _panel), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    // It stands on the bottom edge of the window.
    expect(tester.getRect(_sheet).bottom, 600);

    // The same words and buttons as the dialog.
    expect(_inPanel(find.text('Cancel this booking?')), findsOneWidget);
    expect(_inPanel(find.text("This can't be undone.")), findsOneWidget);
    final keep = _inPanel(find.widgetWithText(TextButton, 'Keep it'));
    final cancel = _inPanel(find.widgetWithText(FilledButton, 'Cancel booking'));
    expect(keep, findsOneWidget);
    expect(cancel, findsOneWidget);

    // Both labels fit on one line, so the two buttons stand side by side at equal width,
    // the primary one on the right.
    final keepRect = tester.getRect(keep);
    final cancelRect = tester.getRect(cancel);
    expect(keepRect.top, cancelRect.top);
    expect(keepRect.width, moreOrLessEquals(cancelRect.width));
    expect(keepRect.right, lessThan(cancelRect.left));
  });

  testWidgets('at 1200 px the same panel opens as an AlertDialog with the same title and buttons', (tester) async {
    _setSize(tester, const Size(1200, 800));
    final container = await _pumpHost(tester);
    container.read(uiControllerProvider.notifier).askCancelBooking('b1');
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_panel, findsOneWidget);
    expect(find.descendant(of: _panel, matching: find.byType(AlertDialog)), findsOneWidget);
    expect(_sheet, findsNothing);

    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('Cancel this booking?')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.text("This can't be undone.")), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.widgetWithText(TextButton, 'Keep it')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.widgetWithText(FilledButton, 'Cancel booking')), findsOneWidget);
    // Centred, as before.
    expect(tester.getCenter(dialog).dx, moreOrLessEquals(600));

    // And it still closes through the UiController.
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(container.read(uiControllerProvider).dialog, isNull);
  });

  testWidgets('swiping the Cancel booking sheet down clears the UiController dialog, as tapping outside did', (tester) async {
    final container = await _pumpHost(tester);
    final ui = container.read(uiControllerProvider.notifier);
    final cancelled = <String>[];
    ui.onConfirmCancelBooking = (id) async => cancelled.add(id);

    ui.askCancelBooking('b1');
    await tester.pumpAndSettle();
    expect(container.read(uiControllerProvider).dialog, isNotNull);

    await tester.fling(find.text('Cancel this booking?'), const Offset(0, 400), 1500);
    await tester.pumpAndSettle();

    expect(_sheet, findsNothing);
    expect(find.text('Cancel this booking?'), findsNothing);
    expect(container.read(uiControllerProvider).dialog, isNull);
    expect(cancelled, isEmpty);

    // The host knows the panel is gone: the next request opens one, and tapping
    // outside it closes it the same way.
    ui.askCancelBooking('b2');
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await tester.tapAt(const Offset(400, 10));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(container.read(uiControllerProvider).dialog, isNull);
    expect(cancelled, isEmpty);
  });

  testWidgets('with the keyboard up on a 360x640 phone the fine dispute keeps its field and Send on screen', (tester) async {
    _setSize(tester, const Size(360, 640));
    final repo = await _pumpFines(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Dispute'));
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);

    // The field takes the focus and the keyboard covers the lower 300 px.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'It was returned on time.');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    const keyboardTop = 640.0 - 300;
    final field = tester.getRect(find.byType(TextField));
    final send = tester.getRect(_sendButton);
    for (final rect in [field, send]) {
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      expect(rect.bottom, lessThanOrEqualTo(keyboardTop));
    }
    // The whole field is inside the part of the panel that scrolls, not behind the buttons.
    final scrolling = tester.getRect(find.descendant(of: _sheet, matching: find.byType(SingleChildScrollView)));
    expect(field.top, greaterThanOrEqualTo(scrolling.top));
    expect(field.bottom, lessThanOrEqualTo(scrolling.bottom));
    expect(field.bottom, lessThanOrEqualTo(send.top));

    // Send is in reach and sends.
    expect(_enabled(tester, _sendButton), true);
    await tester.tap(_sendButton);
    await tester.pumpAndSettle();
    expect(repo.disputes, [(fineId: 'f1', reason: 'It was returned on time.')]);
    expect(_sheet, findsNothing);
    await _letToastGo(tester);
  });

  testWidgets('at 320 px and 2.0 text the Return panel stacks Cancel and Return without overflow', (tester) async {
    _setSize(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = await _pumpHost(tester);
    container.read(uiControllerProvider.notifier).askReturnLoan('loan1');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_sheet, findsOneWidget);

    // Stacked full width, the primary action on top, each label on one line.
    final cancel = find.widgetWithText(TextButton, 'Cancel');
    final ret = find.widgetWithText(FilledButton, 'Return');
    final cancelRect = tester.getRect(cancel);
    final returnRect = tester.getRect(ret);
    expect(returnRect.bottom, lessThanOrEqualTo(cancelRect.top));
    expect(returnRect.width, moreOrLessEquals(cancelRect.width));
    expect(returnRect.width, moreOrLessEquals(320 - 2 * 24));
    for (final label in ['Cancel', 'Return']) {
      // A label on one line is as wide as its text unwrapped.
      final text = tester.renderObject<RenderParagraph>(_inPanel(find.text(label)));
      expect(text.size.width, moreOrLessEquals(text.getMaxIntrinsicWidth(double.infinity), epsilon: 0.01), reason: '$label on one line');
    }
    expect(returnRect.bottom, lessThanOrEqualTo(640));
    expect(cancelRect.bottom, lessThanOrEqualTo(640));

    // Ticking the box makes the panel long; it still scrolls rather than overflowing.
    await tester.ensureVisible(find.text('Report a problem with this copy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report a problem with this copy'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Send gives a light impact and sends once; a disabled Send stays disabled', (tester) async {
    final impacts = _recordLightImpacts(tester);

    // The fine dispute.
    final fines = await _pumpFines(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Dispute'));
    await tester.pumpAndSettle();
    expect(_enabled(tester, _sendButton), false);
    await tester.tap(_sendButton, warnIfMissed: false);
    await tester.pump();
    expect(impacts, isEmpty);
    expect(fines.disputes, isEmpty);
    await tester.enterText(find.byType(TextField), 'It was returned on time.');
    await tester.pump();
    await tester.tap(_sendButton);
    await tester.pumpAndSettle();
    expect(impacts, hasLength(1));
    expect(fines.disputes, hasLength(1));
    await _letToastGo(tester);

    // The seat report and the no-show dispute, on My Bookings.
    impacts.clear();
    final start = DateTime.now().subtract(const Duration(days: 2));
    final bookings = MockBookingRepository(bookings: [
      ResourceBooking(
        id: 'b1', resourceId: 'res-b1', resourceName: 'Seat A1', type: ResourceType.seat, startTime: start,
        endTime: start.add(const Duration(hours: 1)), status: BookingStatus.released, canReport: true,
        noShow: const NoShowInfo(canDispute: true),
      ),
    ]);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(bookings: bookings),
      child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookingsScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Report a problem'));
    await tester.pumpAndSettle();
    expect(_enabled(tester, _sendButton), false);
    await tester.tap(_sendButton, warnIfMissed: false);
    await tester.pump();
    expect(impacts, isEmpty);
    await tester.tap(_inPanel(find.text('Dirty')));
    await tester.pumpAndSettle();
    await tester.tap(_sendButton);
    await tester.pumpAndSettle();
    expect(impacts, hasLength(1));
    expect(bookings.reports, hasLength(1));
    await _letToastGo(tester);

    impacts.clear();
    await tester.tap(find.widgetWithText(TextButton, 'Dispute'));
    await tester.pumpAndSettle();
    expect(_enabled(tester, _sendButton), false);
    await tester.tap(_sendButton, warnIfMissed: false);
    await tester.pump();
    expect(impacts, isEmpty);
    await tester.enterText(find.byType(TextField), 'The scanner was down.');
    await tester.pump();
    await tester.tap(_sendButton);
    await tester.pumpAndSettle();
    expect(impacts, hasLength(1));
    expect(bookings.noShowDisputes, [(bookingId: 'b1', reason: 'The scanner was down.')]);
    await _letToastGo(tester);
  });

  testWidgets('Return and Cancel booking give a light impact; Keep it and Got it do not', (tester) async {
    final impacts = _recordLightImpacts(tester);
    final container = await _pumpHost(tester);
    final ui = container.read(uiControllerProvider.notifier);
    final returned = <String>[];
    final cancelled = <String>[];
    ui.onConfirmReturnLoan = (id, report) async => returned.add(id);
    ui.onConfirmCancelBooking = (id) async => cancelled.add(id);

    ui.askReturnLoan('loan1');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Return'));
    await tester.pumpAndSettle();
    expect(impacts, hasLength(1));
    expect(returned, ['loan1']);
    await _letToastGo(tester);

    ui.askCancelBooking('b1');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Keep it'));
    await tester.pumpAndSettle();
    expect(impacts, hasLength(1));
    ui.askCancelBooking('b1');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel booking'));
    await tester.pumpAndSettle();
    expect(impacts, hasLength(2));
    expect(cancelled, ['b1']);
    await _letToastGo(tester);

    ui.showReliabilityInfo();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Got it'));
    await tester.pumpAndSettle();
    expect(impacts, hasLength(2));
    expect(_sheet, findsNothing);
  });

  testWidgets('under reduce motion the sheet is in place on its first frame', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = await _pumpHost(tester);
    container.read(uiControllerProvider.notifier).askCancelBooking('b1');
    await tester.pump();

    expect(_sheet, findsOneWidget);
    expect(tester.getRect(_sheet).bottom, 600);
    await tester.pumpAndSettle();
  });
}
