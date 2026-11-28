// test/features/catalog/book_detail_screen_test.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/api_exception.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/ui/toast_overlay.dart';
import 'package:smartlib_frontend/features/borrow_requests/borrow_request_repository.dart';
import 'package:smartlib_frontend/features/catalog/book_detail_screen.dart';
import 'package:smartlib_frontend/features/catalog/book_repository.dart';
import 'package:smartlib_frontend/features/loans/loan_repository.dart';
import 'package:smartlib_frontend/features/waitlist/waitlist_repository.dart';
import 'package:smartlib_frontend/models/book.dart';
import 'package:smartlib_frontend/models/borrow_request.dart';
import 'package:smartlib_frontend/models/loan.dart';
import 'package:smartlib_frontend/models/reservation.dart';
import 'package:smartlib_frontend/models/return_report.dart';
import 'package:smartlib_frontend/widgets/book_cover.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import 'package:smartlib_frontend/widgets/loading_skeleton.dart';
import '../../support/mock_overrides.dart';

/// The demo student's loans without b1, so b1 can be requested.
class _CleanLoanRepository implements LoanRepository {
  _CleanLoanRepository() {
    final now = DateTime.now();
    _loans = [
      Loan(id: 'loan2', bookId: 'b3', dueDate: now.add(const Duration(days: 2)), status: LoanStatus.normal, fineAmount: 0, canRenew: true),
      Loan(id: 'loan3', bookId: 'b4', dueDate: now.subtract(const Duration(days: 3)), status: LoanStatus.overdue, fineAmount: 30, canRenew: true),
      Loan(id: 'loan4', bookId: 'b8', dueDate: now.add(const Duration(days: 5)), status: LoanStatus.normal, fineAmount: 0, canRenew: false, blockedReason: '1 student is waiting for this title.'),
    ];
  }

  late List<Loan> _loans;

  @override
  Future<List<Loan>> activeLoans() async => List.of(_loans);

  @override
  Future<Loan> renew(String loanId) async => _loans.firstWhere((l) => l.id == loanId);

  @override
  Future<void> returnLoan(String loanId, {ReturnReport? report}) async => _loans.removeWhere((l) => l.id == loanId);

  /// Stands in for a librarian approving: the request becomes this loan.
  void approve(String bookId) => _loans.insert(
        0,
        Loan(id: 'loan-$bookId', bookId: bookId, dueDate: DateTime.now().add(const Duration(days: 14)), status: LoanStatus.normal, fineAmount: 0, canRenew: true),
      );
}

/// The mock, recording what was requested and refusing on demand.
class _Requests extends MockBorrowRequestRepository {
  _Requests({super.requests}) : super(MockBookRepository());

  final createdFor = <String>[];
  Object? refuseWith;

  @override
  Future<BorrowRequest> create(String bookId) async {
    createdFor.add(bookId);
    if (refuseWith != null) throw refuseWith!;
    return super.create(bookId);
  }
}

BorrowRequest _answered(BorrowRequestStatus status, {String? reason}) {
  final requestedAt = DateTime.now().subtract(const Duration(hours: 3));
  return BorrowRequest(
    id: 'br-old', bookId: 'b1', bookTitle: 'Introduction to Algorithms', status: status,
    requestedAt: requestedAt, expiresAt: requestedAt.add(const Duration(hours: 24)),
    decidedAt: requestedAt.add(const Duration(hours: 1)), declineReason: reason,
  );
}

/// b1 with one free copy: a request takes it off the shelf, an answer puts it back.
class _LastCopyShelf extends MockBookRepository {
  int available = 1;

  @override
  Future<Book?> getById(String id) async => Book(
      id: 'b1', title: 'Atomic Habits', author: 'James Clear', genre: 'Self-help', description: 'd',
      totalCopies: 4, availableCopies: available, heldCopies: 0, waitlistCount: 0);
}

class _LastCopyRequests extends MockBorrowRequestRepository {
  _LastCopyRequests(this._shelf) : super(_shelf);

  final _LastCopyShelf _shelf;

  @override
  Future<BorrowRequest> create(String bookId) async {
    _shelf.available = 0;
    return super.create(bookId);
  }

  @override
  void decide(String bookId, BorrowRequestStatus status, {String? reason}) {
    _shelf.available = 1;
    super.decide(bookId, status, reason: reason);
  }
}

/// The mock, with the server's answer to a cancel held back until [release].
class _SlowCancel extends MockBorrowRequestRepository {
  _SlowCancel() : super(MockBookRepository());

  final release = Completer<void>();
  int cancels = 0;

  @override
  Future<void> cancel(String requestId) async {
    cancels++;
    await release.future;
    return super.cancel(requestId);
  }
}

/// b9 with its one shelf copy held for a student on the waitlist.
class _HeldCopyBookRepository extends MockBookRepository {
  @override
  Future<Book?> getById(String id) async => const Book(
      id: 'b9', title: 'The Midnight Library', author: 'Matt Haig', genre: 'Fiction', description: 'd',
      totalCopies: 2, availableCopies: 1, heldCopies: 1, waitlistCount: 0);
}

/// The mock catalog, with every book held back until [release], so the page stays loading.
class _HeldBookRepository extends MockBookRepository {
  final release = Completer<void>();

  @override
  Future<Book?> getById(String id) async {
    await release.future;
    return super.getById(id);
  }
}

void main() {
  testWidgets('an available book offers Request to borrow and its copy count', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: _CleanLoanRepository()),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 of 4 copies available'), findsOneWidget);
    expect(find.text('Request to borrow'), findsOneWidget);
  });

  testWidgets('requesting shows the pending state with its deadline, after exactly one request', (tester) async {
    final requests = _Requests();
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), borrowRequests: requests),
      child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Requested — waiting for a librarian. Expires tomorrow, '), findsOneWidget);
    expect(find.text('Cancel request'), findsOneWidget);
    expect(find.text('Request sent. A librarian will review it soon.'), findsOneWidget);
    expect(requests.createdFor, ['b1']);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a refused request says why, and does not claim it was sent', (tester) async {
    final requests = _Requests()..refuseWith = const ConflictException('No available copies right now.');
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), borrowRequests: requests),
      child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pump();
    await tester.pump();

    expect(find.text('No available copies right now.'), findsOneWidget);
    expect(find.textContaining('Requested —'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Cancel request withdraws it', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: _CleanLoanRepository()),
      child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('Cancel request'));
    await tester.pumpAndSettle();

    expect(find.text('Request cancelled.'), findsOneWidget);
    expect(find.text('Request to borrow'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Cancel request is off while the cancel is in flight, so a second tap cannot send a second one', (tester) async {
    final requests = _SlowCancel();
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), borrowRequests: requests),
      child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('Cancel request'));
    await tester.pump();

    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Cancel request')).onPressed, isNull);
    expect(requests.cancels, 1);

    requests.release.complete();
    await tester.pumpAndSettle();
    expect(find.text('Request cancelled.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('when the last free copy comes back after a decline, the re-check offers Request again, not the waitlist', (tester) async {
    final shelf = _LastCopyShelf();
    final requests = _LastCopyRequests(shelf);
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(books: shelf, loans: _CleanLoanRepository(), borrowRequests: requests),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Requested —'), findsOneWidget);

    requests.decide('b1', BorrowRequestStatus.declined);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(find.text('Request again'), findsOneWidget);
    expect(find.text('Join Waitlist'), findsNothing);
  });

  testWidgets('a declined request says why, and offers Request again', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(
        loans: _CleanLoanRepository(),
        borrowRequests: _Requests(requests: [_answered(BorrowRequestStatus.declined, reason: 'Reserved for a course')]),
      ),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Your request was declined: Reserved for a course'), findsOneWidget);
    expect(find.text('Request again'), findsOneWidget);
  });

  testWidgets('a decline without a reason says the library declined it', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(
        loans: _CleanLoanRepository(),
        borrowRequests: _Requests(requests: [_answered(BorrowRequestStatus.declined)]),
      ),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Your request was declined by the library.'), findsOneWidget);
  });

  testWidgets('an expired request says so, and offers Request again', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(
        loans: _CleanLoanRepository(),
        borrowRequests: _Requests(requests: [_answered(BorrowRequestStatus.expired)]),
      ),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Your request expired before a librarian approved it.'), findsOneWidget);
    expect(find.text('Request again'), findsOneWidget);
  });

  testWidgets('while a request waits, the page re-checks every 30 seconds and shows the loan once approved', (tester) async {
    final loans = _CleanLoanRepository();
    final requests = _Requests();
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(loans: loans, borrowRequests: requests),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b1')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request to borrow'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Requested —'), findsOneWidget);

    loans.approve('b1');
    requests.decide('b1', BorrowRequestStatus.approved);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(find.text('Borrowed — see My Loans for the due date'), findsOneWidget);
  });

  testWidgets('an unavailable book shows the waitlist copy and Join Waitlist button', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: mockRepositoryOverrides(), child: MaterialApp(
      theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b2'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('2 people ahead of you on the waitlist.'), findsOneWidget);
    expect(find.text('Join Waitlist'), findsOneWidget);
  });

  group('the waitlist', () {
    testWidgets('after joining, the screen shows your place in line -- and still does when you come back', (tester) async {
      // It used to forget as soon as you left the screen, and offer Join again.
      final container = ProviderContainer(overrides: mockRepositoryOverrides(loans: _CleanLoanRepository()));
      addTearDown(container.dispose);
      Widget app(Widget home) => UncontrolledProviderScope(
          container: container, child: MaterialApp(theme: buildSmartLibTheme(), home: home));

      await tester.pumpWidget(app(const BookDetailScreen(bookId: 'b2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join Waitlist'));
      await tester.pumpAndSettle();
      // b2 already has two students queued.
      expect(find.text("You're #3 in line."), findsOneWidget);

      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpWidget(app(const BookDetailScreen(bookId: 'b2')));
      await tester.pumpAndSettle();
      expect(find.text("You're #3 in line."), findsOneWidget);
      expect(find.text('Join Waitlist'), findsNothing);
    });

    testWidgets('Leave waitlist takes you out of the queue', (tester) async {
      final waitlist = MockWaitlistRepository(MockBookRepository(), reservations: const [
        Reservation(id: 'res-b2', bookId: 'b2', status: ReservationStatus.waiting, queuePosition: 3),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), waitlist: waitlist),
        child: MaterialApp(theme: buildSmartLibTheme(), builder: withToasts, home: const BookDetailScreen(bookId: 'b2')),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave waitlist'));
      await tester.pumpAndSettle();

      expect(find.text("You've left the waitlist."), findsOneWidget);
      expect(find.text('Join Waitlist'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a copy held for you says until when, and Request to borrow asks for it', (tester) async {
      // Nobody else can take it, so it's the one case where the request button
      // shows even though the shelf copy is held.
      final waitlist = MockWaitlistRepository(MockBookRepository(), reservations: [
        Reservation(id: 'res-b9', bookId: 'b9', status: ReservationStatus.held, claimExpiresAt: DateTime.now().add(const Duration(hours: 30))),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), books: _HeldCopyBookRepository(), waitlist: waitlist),
        child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b9')),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('A copy is held for you until'), findsOneWidget);
      expect(find.text('Join Waitlist'), findsNothing);

      await tester.tap(find.text('Request to borrow'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Requested — waiting for a librarian'), findsOneWidget);
    });

    testWidgets("copies held for other students aren't offered -- it's Join Waitlist instead", (tester) async {
      // The server refuses anyone but the claimant, so a request button here
      // could only ever fail.
      await tester.pumpWidget(ProviderScope(
        overrides: mockRepositoryOverrides(loans: _CleanLoanRepository(), books: _HeldCopyBookRepository()),
        child: MaterialApp(theme: buildSmartLibTheme(), home: const BookDetailScreen(bookId: 'b9')),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Request to borrow'), findsNothing);
      expect(find.text('Every copy on the shelf is held for a student on the waitlist.'), findsOneWidget);
      expect(find.text('Join Waitlist'), findsOneWidget);
    });
  });

  group('the redesigned layout', () {
    /// The one availability Card: every status line and button of a state sits in it.
    final availabilityCard = find.byType(Card);

    Widget detail(
      String bookId, {
      BookRepository? books,
      LoanRepository? loans,
      WaitlistRepository? waitlist,
      BorrowRequestRepository? borrowRequests,
      double textScale = 1,
    }) =>
        ProviderScope(
          // Fresh controllers for every state a test walks through.
          key: UniqueKey(),
          overrides: mockRepositoryOverrides(books: books, loans: loans ?? _CleanLoanRepository(), waitlist: waitlist, borrowRequests: borrowRequests),
          child: MaterialApp(
            theme: buildSmartLibTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: BookDetailScreen(bookId: bookId),
          ),
        );

    void useWindow(WidgetTester tester, double width, [double height = 800]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, height);
      addTearDown(tester.view.reset);
    }

    testWidgets('book details keeps its order: header, genre chip, description, then the availability card', (tester) async {
      await tester.pumpWidget(detail('b1'));
      await tester.pumpAndSettle();

      final cover = tester.getTopLeft(find.byType(BookCover)).dy;
      final title = tester.getTopLeft(find.text('Introduction to Algorithms')).dy;
      final author = tester.getTopLeft(find.text('Cormen, Leiserson, Rivest & Stein')).dy;
      final chip = tester.getTopLeft(find.widgetWithText(Chip, 'Algorithms')).dy;
      final description = tester.getTopLeft(find.textContaining('The standard reference on algorithm design')).dy;
      final card = tester.getTopLeft(availabilityCard).dy;

      expect(title, lessThanOrEqualTo(author));
      expect(cover, lessThan(chip));
      expect(author, lessThan(chip));
      expect(chip, lessThan(description));
      expect(description, lessThan(card));
      // One Card, and no sticky bar under the body.
      expect(availabilityCard, findsOneWidget);
      expect(find.byType(BottomAppBar), findsNothing);
    });

    testWidgets('the header is a 120 x 168 cover with a headlineSmall title and a bodyLarge author, and the Card pads 16', (tester) async {
      await tester.pumpWidget(detail('b1'));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(BookCover)), const Size(120, 168));
      final theme = Theme.of(tester.element(find.byType(BookCover)));
      expect(tester.widget<Text>(find.text('Introduction to Algorithms')).style, theme.textTheme.headlineSmall);
      expect(
        tester.widget<Text>(find.text('Cormen, Leiserson, Rivest & Stein')).style,
        theme.textTheme.bodyLarge!.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );

      // 16 dp between the Card's edge and what is inside it, on the left, right and bottom.
      final card = tester.getRect(availabilityCard);
      final button = tester.getRect(find.widgetWithText(FilledButton, 'Request to borrow'));
      expect(button.left - card.left, 16);
      expect(card.right - button.right, 16);
      expect(card.bottom - button.bottom, 16);
      expect(tester.getTopLeft(find.byIcon(Icons.check_circle)).dx - card.left, 16);
    });

    testWidgets('a free copy shows its count and Request to borrow inside the same Card', (tester) async {
      await tester.pumpWidget(detail('b1'));
      await tester.pumpAndSettle();

      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text('1 of 4 copies available')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(FilledButton, 'Request to borrow')), findsOneWidget);
    });

    testWidgets('with none free the status lines and the outlined Join Waitlist share one Card', (tester) async {
      await tester.pumpWidget(detail('b2', loans: _CleanLoanRepository()));
      await tester.pumpAndSettle();

      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text('Currently unavailable')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text('2 people ahead of you on the waitlist.')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(OutlinedButton, 'Join Waitlist')), findsOneWidget);
    });

    testWidgets('a held copy, a place in line, a pending request and a loan each keep their lines with their buttons in the one Card', (tester) async {
      // A copy held for you: the line, Request to borrow (filled) and the release.
      await tester.pumpWidget(detail(
        'b9',
        books: _HeldCopyBookRepository(),
        waitlist: MockWaitlistRepository(MockBookRepository(), reservations: [
          Reservation(id: 'res-b9', bookId: 'b9', status: ReservationStatus.held, claimExpiresAt: DateTime.now().add(const Duration(hours: 30))),
        ]),
      ));
      await tester.pumpAndSettle();
      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.textContaining('A copy is held for you until')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(FilledButton, 'Request to borrow')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(TextButton, 'Release it to the next student')), findsOneWidget);

      // On the waitlist: both lines and Leave waitlist (text).
      await tester.pumpWidget(detail(
        'b2',
        waitlist: MockWaitlistRepository(MockBookRepository(), reservations: const [
          Reservation(id: 'res-b2', bookId: 'b2', status: ReservationStatus.waiting, queuePosition: 3),
        ]),
      ));
      await tester.pumpAndSettle();
      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text('Currently unavailable')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text("You're #3 in line.")), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(TextButton, 'Leave waitlist')), findsOneWidget);

      // A pending request: its line and Cancel request (text).
      final requestedAt = DateTime.now().subtract(const Duration(hours: 1));
      await tester.pumpWidget(detail(
        'b1',
        borrowRequests: _Requests(requests: [
          BorrowRequest(
            id: 'br-p', bookId: 'b1', bookTitle: 'Introduction to Algorithms', status: BorrowRequestStatus.pending,
            requestedAt: requestedAt, expiresAt: requestedAt.add(const Duration(hours: 24)),
          ),
        ]),
      ));
      await tester.pumpAndSettle();
      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.textContaining('Requested — waiting for a librarian. Expires')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(TextButton, 'Cancel request')), findsOneWidget);

      // Already borrowed (the mock's own loans hold b1): the count and the link.
      await tester.pumpWidget(detail('b1', loans: MockLoanRepository()));
      await tester.pumpAndSettle();
      expect(availabilityCard, findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.text('1 of 4 copies available')), findsOneWidget);
      expect(find.descendant(of: availabilityCard, matching: find.widgetWithText(TextButton, 'Borrowed — see My Loans for the due date')), findsOneWidget);
    });

    testWidgets('a declined request keeps its outcome line above Request again, in the Card', (tester) async {
      await tester.pumpWidget(detail(
        'b1',
        borrowRequests: _Requests(requests: [_answered(BorrowRequestStatus.declined, reason: 'Reserved for a course')]),
      ));
      await tester.pumpAndSettle();

      expect(availabilityCard, findsOneWidget);
      final outcome = find.descendant(of: availabilityCard, matching: find.text('Your request was declined: Reserved for a course'));
      final again = find.descendant(of: availabilityCard, matching: find.widgetWithText(FilledButton, 'Request again'));
      expect(outcome, findsOneWidget);
      expect(again, findsOneWidget);
      expect(tester.getTopLeft(outcome).dy, lessThan(tester.getTopLeft(again).dy));
    });

    testWidgets('at 1200 px book details is at most 720 wide', (tester) async {
      useWindow(tester, 1200);
      await tester.pumpWidget(detail('b1'));
      await tester.pumpAndSettle();

      expect(tester.getSize(availabilityCard).width, 720);
      // The column is capped, the scroll area around it is not.
      expect(tester.getSize(find.byType(ContentWidth)).width, 1200 - 2 * 24);
      // Centred in the window, with the header starting at the column's left edge.
      expect(tester.getCenter(availabilityCard).dx, 600);
      expect(tester.getTopLeft(find.byType(BookCover)).dx, 240);
    });

    testWidgets('at 1200 px the loading placeholder takes the loaded page\'s width and corner, so nothing jumps', (tester) async {
      useWindow(tester, 1200);
      final books = _HeldBookRepository();
      await tester.pumpWidget(detail('b1', books: books));
      await tester.pump();

      final skeleton = find.byType(LoadingSkeleton);
      expect(tester.getSize(skeleton).width, 720);
      final placeholderCorner = tester.getTopLeft(skeleton);

      books.release.complete();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BookCover)), placeholderCorner);
    });

    testWidgets('below 840 px book details fills the width inside its gutter', (tester) async {
      useWindow(tester, 800);
      await tester.pumpWidget(detail('b1'));
      await tester.pumpAndSettle();

      expect(tester.getSize(availabilityCard).width, 800 - 2 * 24);
    });

    testWidgets('book details at 320 px wide with 2.0 text renders without overflow', (tester) async {
      useWindow(tester, 320, 1200);
      // A free copy, a copy held for you, and none free: the three that start with an icon or a long line.
      await tester.pumpWidget(detail('b1', textScale: 2));
      await tester.pumpAndSettle();
      expect(find.text('Request to borrow'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(detail(
        'b9',
        books: _HeldCopyBookRepository(),
        waitlist: MockWaitlistRepository(MockBookRepository(), reservations: [
          Reservation(id: 'res-b9', bookId: 'b9', status: ReservationStatus.held, claimExpiresAt: DateTime.now().add(const Duration(hours: 30))),
        ]),
        textScale: 2,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Release it to the next student'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(detail('b2', textScale: 2));
      await tester.pumpAndSettle();
      expect(find.text('Join Waitlist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
