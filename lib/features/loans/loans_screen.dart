// lib/features/loans/loans_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/clock.dart';
import '../../core/theme/dimens.dart';
import '../../core/theme/smartlib_tokens.dart';
import '../../core/time_format.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/ui_controller.dart';
import '../../models/borrow_request.dart';
import '../../models/loan.dart';
import '../../models/reservation.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/growing_body.dart';
import '../../widgets/kit.dart';
import '../../widgets/loading_skeleton.dart';
import '../../widgets/pending_refresh.dart';
import '../borrow_requests/borrow_requests_controller.dart';
import '../catalog/catalog_providers.dart';
import '../fines/fines_controller.dart';
import '../fines/fines_section.dart';
import '../notices/notices_controller.dart';
import '../notices/notices_section.dart';
import '../waitlist/waitlist_controller.dart';
import 'loans_controller.dart';

const _updateTheApp = "Update the app to see this item's status.";

/// [cards] one under the other, a card gap apart.
Widget _cardColumn(List<Widget> cards) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.cardGap,
      children: cards,
    );

class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});
  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  // Requests being withdrawn: their Cancel button is off until the server answers.
  final _cancelling = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(uiControllerProvider.notifier).onConfirmReturnLoan =
          (id, report) => ref.read(loansControllerProvider.notifier).returnLoan(id, report: report);
      _refreshOnOpen();
    });
  }

  /// The lists were loaded when the student first needed them (the loans usually
  /// on Home), so they can predate a payment, a waive or adjustment of a fine, a
  /// loan a librarian marked lost, or a notice the library wrote. Each time this
  /// screen opens it asks the server once for each, quietly: a failure keeps what
  /// is on screen. A list still loading is itself that fresh fetch, so only that
  /// one is skipped (the fines and notices are first loaded by this screen, while
  /// the loans were usually loaded long before). Each visit to the tab builds a
  /// new screen (the tabs are a plain ShellRoute), so this runs on every visit.
  void _refreshOnOpen() {
    if (!mounted) return;
    if (!ref.read(loansControllerProvider).isLoading) {
      ref.read(loansControllerProvider.notifier).refreshQuietly();
    }
    if (!ref.read(finesControllerProvider).isLoading) {
      ref.read(finesControllerProvider.notifier).refreshQuietly();
    }
    if (!ref.read(noticesControllerProvider).isLoading) {
      ref.read(noticesControllerProvider.notifier).refreshQuietly();
    }
  }

  String _dueLabel(DateTime d) => '${d.month}/${d.day}';

  // The 30-second re-check while a request waits: an approval turns it into
  // a loan, so both lists are refetched, quietly.
  void _recheck() {
    ref.read(borrowRequestsControllerProvider.notifier).refreshQuietly();
    ref.read(loansControllerProvider.notifier).refreshQuietly();
  }

  Future<void> _cancelRequest(BorrowRequest r) async {
    setState(() => _cancelling.add(r.id));
    try {
      await ref
          .read(uiControllerProvider.notifier)
          .attempt(() => ref.read(borrowRequestsControllerProvider.notifier).cancel(r.id), success: 'Request cancelled.');
    } finally {
      if (mounted) setState(() => _cancelling.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loans = ref.watch(loansControllerProvider);
    // When a different student logs in these lists rebuild, and Riverpod carries the
    // last student's list along on the loading state (`isReloading`) and beside the
    // error if the fetch fails, so `.value` would still be theirs. Read as not
    // loaded until this student's answer arrives. (The loans need no guard:
    // `loans.when` shows its loading or error branch there.)
    T? own<T>(AsyncValue<T> list) => list.isReloading || list.hasError ? null : list.value;
    // Held copies first: they pass to the next student when the hold runs out.
    final waitlist = [...?own(ref.watch(waitlistControllerProvider))]
      ..sort((a, b) => a.status == b.status ? 0 : (a.status == ReservationStatus.held ? -1 : 1));
    final requests = (own(ref.watch(borrowRequestsControllerProvider)) ?? const <BorrowRequest>[]).latestPerBook();
    // Known to be empty, not merely not loaded yet: a student with fines but
    // nothing else must not see the empty state flash first.
    final noFines = own(ref.watch(finesControllerProvider))?.fines.isEmpty ?? false;
    // A student whose only news is a notice (the outcome of a report on a book they
    // returned) must see it, not the empty state, so that waits for the notices too.
    // Only the ones this screen shows count: a booking notice is My Bookings', so it
    // neither shows here nor keeps the empty state away. They are secondary, though: a
    // list that could not be loaded does not keep the empty state away. The error shows
    // at once, retries included; a loading state still holding the last student's error
    // is not theirs (as for the fines below).
    final noticesState = ref.watch(noticesControllerProvider);
    final noticesFailed = noticesState.hasError && (!noticesState.isLoading || noticesState.retrying);
    final noNotices = noticesFailed || (own(noticesState)?.every((n) => !loanNoticeKinds.contains(n.kind)) ?? false);
    return PendingRefresh(
      active: requests.anyPending,
      onTick: _recheck,
      child: Scaffold(
        appBar: AppBar(title: const Text('My Loans')),
        body: loans.when(
          loading: () => ListView(padding: EdgeInsets.all(pageGutter(context)), children: const [
            LoadingSkeleton(height: 84, borderRadius: Radii.lg),
            SizedBox(height: Space.cardGap),
            LoadingSkeleton(height: 84, borderRadius: Radii.lg),
          ]),
          error: (e, st) => ErrorState(title: "Couldn't load your loans", onRetry: () => ref.invalidate(loansControllerProvider)),
          data: (items) {
            if (items.isEmpty && waitlist.isEmpty && requests.isEmpty && noFines && noNotices) {
              return EmptyState(
                icon: Icons.menu_book, title: 'No active loans',
                body: 'Search the catalog to borrow your first book.',
                actionLabel: 'Browse the catalog',
                onAction: () => context.go('/search'),
              );
            }
            final theme = Theme.of(context);
            return ListView(
              padding: EdgeInsets.all(pageGutter(context)),
              children: [
                // The loan and fine kinds (and any this version doesn't know); the booking
                // ones are My Bookings'. Hides itself when there are none, while they load and
                // when they fail.
                NoticesSection(kinds: loanNoticeKinds),
                if (requests.isNotEmpty) ...[
                  const SectionHeader(title: 'Requests'),
                  _cardColumn([for (final r in requests) _requestCard(context, r)]),
                  const SizedBox(height: Space.s24),
                ],
                if (waitlist.isNotEmpty) ...[
                  const SectionHeader(title: 'Waitlist'),
                  _cardColumn([for (final r in waitlist) _waitlistCard(context, r)]),
                  const SizedBox(height: Space.s24),
                ],
                // The Fines section is always below, so the loans are always headed.
                const SectionHeader(title: 'On loan'),
                if (items.isEmpty)
                  Text('No active loans.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))
                else
                  _cardColumn([for (final l in items) _loanCard(context, l)]),
                const SizedBox(height: Space.s24),
                const FinesSection(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _requestCard(BuildContext context, BorrowRequest r) {
    final book = ref.watch(bookByIdProvider(r.bookId)).value;
    final status = switch (r.status) {
      BorrowRequestStatus.pending =>
        'Waiting for a librarian · expires ${dayTimeLabel(r.expiresAt, now: ref.read(clockProvider)())}',
      BorrowRequestStatus.declined => r.declineReason == null ? 'Declined by the library' : 'Declined — ${r.declineReason}',
      BorrowRequestStatus.expired => 'Expired — no librarian approved it in time',
      _ => _updateTheApp,
    };
    // Cancel is under the tile, not its trailing widget: at a large text size the button
    // alone is wider than the tile, which ListTile refuses to lay out.
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: book == null ? null : BookCover(book: book, width: 30, height: 42),
            title: Text(r.bookTitle),
            subtitle: Text(status),
            onTap: () => context.push('/book/${r.bookId}'),
          ),
          if (r.status == BorrowRequestStatus.pending)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: Space.s8, bottom: Space.s8),
                child: TextButton(
                  onPressed: _cancelling.contains(r.id) ? null : () => _cancelRequest(r),
                  child: const Text('Cancel request'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _waitlistCard(BuildContext context, Reservation r) {
    final book = ref.watch(bookByIdProvider(r.bookId)).value;
    final until = r.claimExpiresAt;
    final status = switch (r.status) {
      ReservationStatus.held => until == null
          ? 'Held for you — borrow it soon'
          : 'Held for you until ${dayTimeLabel(until, now: ref.read(clockProvider)())} — borrow it before then',
      ReservationStatus.waiting => r.queuePosition == null ? 'On the waitlist' : '#${r.queuePosition} in line',
      ReservationStatus.unknown => _updateTheApp,
    };
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: book == null ? null : BookCover(book: book, width: 30, height: 42),
        title: Text(book?.title ?? ''),
        subtitle: Text(status, style: r.status == ReservationStatus.held ? const TextStyle(fontWeight: FontWeight.w600) : null),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/book/${r.bookId}'),
      ),
    );
  }

  Widget _loanCard(BuildContext context, Loan l) {
    final book = ref.watch(bookByIdProvider(l.bookId)).value;
    if (l.status == LoanStatus.unknown) {
      return Card(
        key: ValueKey(l.id),
        margin: EdgeInsets.zero,
        child: ListTile(title: Text(book?.title ?? ''), subtitle: const Text(_updateTheApp)),
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final detail = theme.textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant);
    final overdue = l.status == LoanStatus.overdue;
    return Card(
      // Keyed by the loan, so when one is returned the next keeps its own card instead of
      // taking over the returned one's and animating its resize.
      key: ValueKey(l.id),
      margin: EdgeInsets.zero,
      // The body grows and shrinks as a line arrives or goes (renewed, a blocked renewal).
      child: GrowingBody(
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (book != null) ...[
                BookCover(book: book, width: 40, height: 56),
                const SizedBox(width: Space.s12),
              ],
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(book?.title ?? '', style: theme.textTheme.titleMedium),
                Text(book?.author ?? '', style: detail),
                const SizedBox(height: Space.s4),
                Text(
                  overdue ? 'Overdue — was due ${_dueLabel(l.dueDate)}' : 'Due ${_dueLabel(l.dueDate)}',
                  style: overdue ? detail.copyWith(color: scheme.error, fontWeight: FontWeight.w600) : detail,
                ),
                if (overdue) Text('Fine: ₹${l.fineAmount} and counting', style: detail.copyWith(color: scheme.error)),
              ])),
            ]),
            if (l.justRenewed) ...[
              const SizedBox(height: Space.s8),
              Text(
                'Renewed — now due ${_dueLabel(l.dueDate)}',
                style: detail.copyWith(color: SmartLibTokens.of(context).success, fontWeight: FontWeight.w600),
              ),
            ],
            if (l.canRenew == false) ...[
              const SizedBox(height: Space.s8),
              Text('Renewal unavailable — ${l.blockedReason}', style: detail),
            ],
            const SizedBox(height: Space.s12),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: confirmHaptic(l.canRenew
                    ? () => ref.read(uiControllerProvider.notifier).attempt(() => ref.read(loansControllerProvider.notifier).renew(l.id))
                    : null),
                child: const Text('Renew'),
              )),
              const SizedBox(width: Space.s8),
              // Off while this loan's return is on the wire (the dialog closed at once, so
              // nothing else shows it): a second return would be refused and its toast
              // would replace "Returned. Thanks for the report."
              Expanded(child: TextButton(
                onPressed: ref.read(loansControllerProvider.notifier).isReturning(l.id)
                    ? null
                    : () => ref.read(uiControllerProvider.notifier).askReturnLoan(l.id),
                child: const Text('Return'),
              )),
            ]),
          ]),
        ),
      ),
    );
  }
}
