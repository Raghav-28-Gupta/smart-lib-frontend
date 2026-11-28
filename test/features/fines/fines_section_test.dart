// test/features/fines/fines_section_test.dart
//
// The Dispute dialog and the Dispute button on a phone-sized surface, under the app
// theme. The dialog's flow (send, refuse, double tap) is covered with My Loans in
// test/features/loans/loans_screen_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/ui/toast_overlay.dart';
import 'package:smartlib_frontend/features/fines/fine_repository.dart';
import 'package:smartlib_frontend/features/fines/fines_controller.dart';
import 'package:smartlib_frontend/features/fines/fines_section.dart';
import 'package:smartlib_frontend/models/fine.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import '../../support/mock_overrides.dart';
import '../../support/note_field_expect.dart';

Fine _fine(
  String id, {
  String item = 'Operating System Concepts',
  double amount = 30,
  double? was,
  FineStatus status = FineStatus.outstanding,
  FineDispute? dispute,
}) =>
    Fine(
      id: id, reason: FineReason.overdue, item: item, amount: amount, originalAmount: was ?? amount,
      status: status, date: DateTime.now().subtract(const Duration(days: 2)), dispute: dispute,
    );

/// The Fines section alone, on a 360 x 740 phone (the app's main platform), under the
/// real theme and with the toast layer as the app mounts it.
Future<MockFineRepository> _pumpFines(WidgetTester tester, {List<Fine>? fines}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 740);
  addTearDown(tester.view.reset);
  final repo = MockFineRepository(fines: fines ?? [_fine('f1')]);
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

final _disputeButtons = find.widgetWithText(TextButton, 'Dispute');
final _reasonField = find.byType(TextField);
final _sendButton = find.widgetWithText(FilledButton, 'Send');

bool _sendEnabled(WidgetTester tester) => tester.widget<FilledButton>(_sendButton).onPressed != null;

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(_disputeButtons.first);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_reasonField, text);
  await tester.pumpAndSettle();
}

void main() {
  group('the Dispute dialog on a 360 x 740 phone', () {
    testWidgets('fits the screen with a long reason, and its field is a rounded rectangle, not a pill', (tester) async {
      await _pumpFines(tester);
      await _openDialog(tester);

      expect(find.text('Dispute this fine'), findsOneWidget);
      expectNoteFieldIsNotAPill(tester, _reasonField); // empty, as it first opens

      // A reason that fills the field and scrolls it (300 characters is about a dozen lines here).
      await _type(tester, List.filled(60, 'delayed').join(' ').substring(0, 300));
      expect(tester.takeException(), isNull);
      expectNoteFieldIsNotAPill(tester, _reasonField);

      // The field and the buttons stay on the screen.
      for (final part in [_reasonField, _sendButton]) {
        final rect = tester.getRect(part);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(360));
        expect(rect.bottom, lessThanOrEqualTo(740));
      }
      expect(_sendEnabled(tester), true);
    });

    testWidgets('keeps the label, the counter and the hint of the dialog it had', (tester) async {
      await _pumpFines(tester);
      await _openDialog(tester);

      expect(find.text('Why do you think this fine is wrong?'), findsOneWidget);
      expect(find.text('0/300'), findsOneWidget);
      await _type(tester, '  It was returned on time.  ');
      expect(find.text('${'It was returned on time.'.length}/300'), findsOneWidget); // trimmed, as the server counts
      expect(find.text(noteTooLongMessage), findsNothing);
    });
  });

  group('the reason limit counts as the server does, in UTF-16 code units of the trimmed text', () {
    // One emoji outside the BMP is a single character to the eye but two code units.
    const emoji = '\u{1F4A5}';

    testWidgets('150 emoji (300 units) are accepted and 151 (302 units, 151 characters to the eye) are refused', (tester) async {
      await _pumpFines(tester);
      await _openDialog(tester);

      final refused = emoji * 151;
      expect(refused.length, 302);
      expect(refused.characters.length, 151); // Flutter's maxLength would count 151 and let it through
      await _type(tester, refused);
      expect(find.text('302/300'), findsOneWidget);
      expect(find.text(noteTooLongMessage), findsOneWidget);
      expect(_sendEnabled(tester), false);
      // The student's own text is left alone, not cut to fit.
      expect(tester.widget<TextField>(_reasonField).controller!.text, refused);

      await _type(tester, emoji * 150);
      expect(find.text('300/300'), findsOneWidget);
      expect(find.text(noteTooLongMessage), findsNothing);
      expect(_sendEnabled(tester), true);
    });

    testWidgets('a Hindi reason counts its vowel signs and conjuncts, not the letters the student sees', (tester) async {
      await _pumpFines(tester);
      await _openDialog(tester);

      // "ki" (a consonant and a vowel sign): one letter to the eye, two code units.
      const ki = 'कि';
      final refused = ki * 151;
      expect(refused.length, 302);
      expect(refused.characters.length, lessThan(300)); // so Flutter's maxLength would have let it through
      await _type(tester, refused);
      expect(find.text('302/300'), findsOneWidget);
      expect(_sendEnabled(tester), false);

      // "kshi" (consonant, virama, consonant, vowel sign): four units for what reads as one or two letters.
      const kshi = 'क्षि';
      expect(kshi.length, 4);
      await _type(tester, kshi * 76); // 304 units
      expect(find.text('304/300'), findsOneWidget);
      expect(_sendEnabled(tester), false);

      await _type(tester, kshi * 75); // 300 units
      expect(find.text('300/300'), findsOneWidget);
      expect(_sendEnabled(tester), true);
    });

    testWidgets('exactly 300 is accepted and 301 is not; spaces around the reason are not counted', (tester) async {
      final repo = await _pumpFines(tester);
      await _openDialog(tester);

      await _type(tester, 'a' * 301);
      expect(find.text('301/300'), findsOneWidget);
      expect(find.text(noteTooLongMessage), findsOneWidget);
      expect(_sendEnabled(tester), false);

      await _type(tester, '   ${'a' * 300}   \n');
      expect(find.text('300/300'), findsOneWidget);
      expect(find.text(noteTooLongMessage), findsNothing);
      expect(_sendEnabled(tester), true);

      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(repo.disputes, [(fineId: 'f1', reason: 'a' * 300)]);
      await tester.pump(const Duration(seconds: 3)); // the toast goes
    });

    testWidgets('over the limit the field says why in words, and the counter is in the error colour', (tester) async {
      await _pumpFines(tester);
      await _openDialog(tester);

      await _type(tester, 'a' * 301);

      final decoration = tester.widget<InputDecorator>(find.descendant(of: _reasonField, matching: find.byType(InputDecorator))).decoration;
      expect(decoration.errorText, noteTooLongMessage);
      final error = Theme.of(tester.element(_reasonField)).colorScheme.error;
      expect(tester.widget<Text>(find.text('301/300')).style?.color, error);

      await _type(tester, 'a' * 300);
      final fits = tester.widget<InputDecorator>(find.descendant(of: _reasonField, matching: find.byType(InputDecorator))).decoration;
      expect(fits.errorText, isNull);
    });
  });

  group('the Dispute button for a screen reader', () {
    testWidgets('names its fine, so several cards do not all say "Dispute"; the visible text is unchanged', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpFines(tester, fines: [
        _fine('f1'),
        _fine('f2', item: 'Sapiens', amount: 20, was: 30, status: FineStatus.adjusted),
        _fine('f3', item: ''),
      ]);

      expect(_disputeButtons, findsNWidgets(3));
      expect(find.bySemanticsLabel('Dispute fine of ₹30 for Operating System Concepts'), findsOneWidget);
      expect(find.bySemanticsLabel('Dispute fine of ₹20 for Sapiens'), findsOneWidget);
      // A fine that names no book or resource has nothing to add after its amount.
      expect(find.bySemanticsLabel('Dispute fine of ₹30'), findsOneWidget);
      handle.dispose();
    });
  });

  group('the fine card', () {
    Finder badge(String label) => find.widgetWithText(StatusBadge, label);
    BadgeTone tone(WidgetTester tester, String label) => tester.widget<StatusBadge>(badge(label)).tone;

    testWidgets("a fine's status word is a StatusBadge with the exact text and the error tone", (tester) async {
      await _pumpFines(tester, fines: [_fine('f1')]);

      expect(badge('Outstanding'), findsOneWidget);
      expect(tester.widget<StatusBadge>(badge('Outstanding')).label, 'Outstanding'); // not upper-cased
      expect(tone(tester, 'Outstanding'), BadgeTone.error);
      // The word is the badge's, not also loose text on the card.
      expect(find.text('Outstanding'), findsOneWidget);
    });

    testWidgets('Paid is success, Waived neutral and Adjusted error (a lowered fine is still owed)', (tester) async {
      await _pumpFines(tester, fines: [
        _fine('f1', status: FineStatus.paid),
        _fine('f2', item: 'Sapiens', amount: 0, was: 40, status: FineStatus.waived),
        _fine('f3', item: 'Atomic Habits', amount: 20, was: 30, status: FineStatus.adjusted),
      ]);

      expect(tone(tester, 'Paid'), BadgeTone.success);
      expect(tone(tester, 'Waived'), BadgeTone.neutral);
      // Fine badges are error, success or neutral only: copper is for actions.
      expect(tone(tester, 'Adjusted'), BadgeTone.error);
    });

    testWidgets('when a fine leaves the list, the next card keeps its own body (no resize animation of the old one)',
        (tester) async {
      final repo = await _pumpFines(tester, fines: [
        _fine('f1'),
        _fine('f2', item: 'Sapiens', amount: 20, was: 30, status: FineStatus.adjusted),
      ]);
      // The card's growing body, the nearest AnimatedSize around its item name.
      Element bodyOf(String item) => find.ancestor(of: find.text(item), matching: find.byType(AnimatedSize)).evaluate().first;
      final before = bodyOf('Sapiens');

      repo.fines = [repo.fines.last];
      await ProviderScope.containerOf(tester.element(find.byType(FinesSection))).read(finesControllerProvider.notifier).refreshQuietly();
      await tester.pump();
      expect(find.text('Operating System Concepts'), findsNothing);
      expect(bodyOf('Sapiens'), same(before));
      await tester.pumpAndSettle();
    });

    testWidgets('the amount is titleMedium on the right, and the item name is titleMedium on the left', (tester) async {
      await _pumpFines(tester, fines: [_fine('f1')]);
      final theme = Theme.of(tester.element(find.byType(FinesSection)));

      final amount = find.text('₹30');
      final item = find.text('Operating System Concepts');
      expect(tester.widget<Text>(amount).style, theme.textTheme.titleMedium);
      expect(tester.widget<Text>(item).style, theme.textTheme.titleMedium);
      expect(tester.getTopLeft(amount).dx, greaterThan(tester.getTopRight(item).dx));
      // At the card's right edge (360 wide, 16 of page gutter, 16 of card padding).
      expect(tester.getTopRight(amount).dx, 360 - 16 - 16);
    });

    testWidgets('a disputed fine shows Under review inside an AnimatedSize', (tester) async {
      await _pumpFines(tester, fines: [_fine('f1', dispute: const FineDispute(status: DisputeStatus.open))]);

      expect(find.text('Under review'), findsOneWidget);
      // A short status, so a warning badge; the fine itself is still outstanding.
      expect(tone(tester, 'Under review'), BadgeTone.warning);
      expect(tone(tester, 'Outstanding'), BadgeTone.error);
      expect(_disputeButtons, findsNothing);
      // The card's body is the one AnimatedSize around it (the medium duration), so a
      // line that arrives (the dispute answered, a read-after-write) grows the card smoothly.
      final body = find.ancestor(of: find.text('Under review'), matching: find.byType(AnimatedSize));
      expect(body, findsOneWidget);
      expect(tester.widget<AnimatedSize>(body).duration, Motion.medium);
    });

    testWidgets('an upheld dispute adds its two lines, and a waived, adjusted or unknown one nothing', (tester) async {
      await _pumpFines(tester, fines: [
        _fine('f1', dispute: const FineDispute(status: DisputeStatus.upheld, note: 'The scan log shows it came back a day late.')),
        _fine('f2', item: 'Sapiens', dispute: const FineDispute(status: DisputeStatus.waived, note: 'Medical leave')),
        _fine('f3', item: 'Atomic Habits', dispute: const FineDispute(status: DisputeStatus.adjusted, note: 'Lowered')),
        _fine('f4', item: 'Deep Work', dispute: const FineDispute(status: DisputeStatus.unknown, note: 'A later reply.')),
      ]);

      expect(find.text('The library kept this fine.'), findsOneWidget);
      expect(find.text('The scan log shows it came back a day late.'), findsOneWidget);
      expect(find.text('Medical leave'), findsNothing);
      expect(find.text('Lowered'), findsNothing);
      expect(find.text('A later reply.'), findsNothing);
      expect(find.text('Under review'), findsNothing);
      expect(_disputeButtons, findsNothing);
    });

    testWidgets('a fine in a status this version does not know says to update the app, with no badge', (tester) async {
      await _pumpFines(tester, fines: [_fine('f1', item: 'Atomic Habits', status: FineStatus.unknown)]);

      expect(find.text("Update the app to see this item's status."), findsOneWidget);
      expect(find.byType(StatusBadge), findsNothing);
      expect(_disputeButtons, findsNothing);
    });

    testWidgets('the section is headed by a SectionHeader that carries "Outstanding: ₹X" only while something is owed', (tester) async {
      await _pumpFines(tester, fines: [_fine('f1'), _fine('f2', item: 'Sapiens', amount: 20, status: FineStatus.adjusted)]);
      final header = find.widgetWithText(SectionHeader, 'Fines');
      expect(header, findsOneWidget);
      expect(find.descendant(of: header, matching: find.text('Outstanding: ₹50')), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pumpFines(tester, fines: [_fine('f1', status: FineStatus.paid)]);
      expect(find.widgetWithText(SectionHeader, 'Fines'), findsOneWidget);
      expect(find.textContaining('Outstanding:'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pumpFines(tester, fines: const []);
      expect(find.text('No fines.'), findsOneWidget);
    });
  });
}
