// test/features/bookings/seat_picker_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/bookings/seat_map_view.dart';
import 'package:smartlib_frontend/features/bookings/seat_picker.dart';
import 'package:smartlib_frontend/models/resource.dart';

/// The picker on its own, at 8 AM on the first day, with nothing picked.
Future<void> _pumpPicker(WidgetTester tester, List<Resource> seats) async {
  await tester.pumpWidget(MaterialApp(
    theme: buildSmartLibTheme(),
    home: Scaffold(
      body: SeatPicker(
        seats: seats,
        dateIndex: 0,
        now: DateTime(2026, 11, 27, 8),
        selectedSlot: null,
        selectedZone: null,
        selectedSeat: null,
        onChooseTime: (_) {},
        onChooseZone: (_) {},
        onPickSeat: (seat, slot) {},
        onSeeTomorrow: () {},
        onShowRooms: () {},
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// The padding of the section label that reads [text]: the nearest Padding above it.
EdgeInsets _labelPadding(WidgetTester tester, String text) =>
    tester.widget<Padding>(find.ancestor(of: find.text(text), matching: find.byType(Padding)).first).padding as EdgeInsets;

const _unplaced = [
  Resource(id: 'x1', name: 'Annex · Desk 1', type: ResourceType.seat, takenSlotsToday: []),
  Resource(id: 'x2', name: 'Annex · Desk 2', type: ResourceType.seat, takenSlotsToday: []),
];

const _placed = Resource(
  id: 'p1',
  name: 'Reading Room A · Desk 1',
  type: ResourceType.seat,
  takenSlotsToday: [],
  location: 'Reading Room A',
  row: 1,
  column: 1,
  zoneFront: 'Windows',
);

void main() {
  // 2:20 PM: 9 AM to 2 PM are over (2 PM closed at 2:15), 3 PM is next.
  final afternoon = DateTime(2026, 11, 27, 14, 20);
  const seats = [Resource(id: 'a', name: 'Desk 1', type: ResourceType.seat, takenSlotsToday: [])];

  group('shownSlot', () {
    test('a chosen slot that is still open is the one shown', () {
      expect(shownSlot(seats, 0, '5:00 PM', now: afternoon), '5:00 PM');
    });

    test('a chosen slot that has passed falls back to the default', () {
      expect(shownSlot(seats, 0, '2:00 PM', now: afternoon), '3:00 PM');
      expect(shownSlot(seats, 0, '9:00 AM', now: afternoon), '3:00 PM');
    });

    test('the same slot on a later day has not passed', () {
      expect(shownSlot(seats, 1, '2:00 PM', now: afternoon), '2:00 PM');
    });

    test('no choice, or a time that is not a slot, falls back to the default', () {
      expect(shownSlot(seats, 0, null, now: afternoon), '3:00 PM');
      expect(shownSlot(seats, 0, '6:30 PM', now: afternoon), '3:00 PM');
    });
  });

  group('the section labels', () {
    testWidgets('with no desk placed, "Not on the map yet" starts at most 12 dp below "Pick a desk"', (tester) async {
      await _pumpPicker(tester, _unplaced);

      expect(find.text('Pick a desk'), findsOneWidget);
      expect(find.text('Not on the map yet'), findsOneWidget);
      final step = tester.getTopLeft(find.text('Not on the map yet')).dy - tester.getBottomLeft(find.text('Pick a desk')).dy;
      expect(step, lessThanOrEqualTo(12), reason: 'it was about 20 dp before');
      expect(step, greaterThan(0));
      // The label that follows a label gives up its top padding to 4; the first keeps 20.
      expect(_labelPadding(tester, 'Pick a desk'), const EdgeInsets.fromLTRB(16, 20, 16, 8));
      expect(_labelPadding(tester, 'Not on the map yet'), const EdgeInsets.fromLTRB(16, 4, 16, 8));
    });

    testWidgets('a label that follows a map and its legend keeps the full top padding', (tester) async {
      await _pumpPicker(tester, [_placed, ..._unplaced]);

      expect(_labelPadding(tester, 'Pick a time'), const EdgeInsets.fromLTRB(16, 20, 16, 8));
      expect(_labelPadding(tester, 'Pick a desk'), const EdgeInsets.fromLTRB(16, 20, 16, 8));
      expect(_labelPadding(tester, 'Not on the map yet'), const EdgeInsets.fromLTRB(16, 20, 16, 8));
    });

    testWidgets('the legend keeps to the spacing scale: 4 from a swatch to its label, 16 between items, 8 between rows', (tester) async {
      await _pumpPicker(tester, [_placed]);
      Rect swatchOf(String label) => tester.getRect(find.descendant(
            of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
            matching: find.byType(DeskFace),
          ));
      expect(tester.getRect(find.text('Your pick')).left - swatchOf('Your pick').right, 4);
      expect(swatchOf('Taken').left - tester.getRect(find.text('Free')).right, 16);
      // Rows only form when the legend wraps, so the run gap is read from the Wrap.
      expect(tester.widget<Wrap>(find.ancestor(of: find.text('Your pick'), matching: find.byType(Wrap)).first).runSpacing, 8);
    });

    testWidgets('a label is titleSmall in onSurfaceVariant', (tester) async {
      await _pumpPicker(tester, [_placed]);
      final theme = Theme.of(tester.element(find.byType(SeatPicker)));

      for (final text in ['Pick a time', 'Pick a desk']) {
        final style = tester.widget<Text>(find.text(text)).style;
        expect(style?.fontSize, theme.textTheme.titleSmall!.fontSize, reason: text);
        expect(style?.fontWeight, theme.textTheme.titleSmall!.fontWeight, reason: text);
        expect(style?.color, theme.colorScheme.onSurfaceVariant, reason: text);
      }
    });
  });
}
