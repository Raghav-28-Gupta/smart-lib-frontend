// lib/features/home/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import '../../core/theme/motion.dart';
import '../../core/ui/breakpoints.dart';
import '../../models/resource_booking.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/kit.dart';
import '../../widgets/pressable.dart';
import '../auth/auth_controller.dart';
import '../bookings/bookings_controller.dart';
import '../catalog/catalog_providers.dart';
import '../loans/loans_controller.dart';
import '../recommendations/recommendation_repository.dart';

const _confirmed = {BookingStatus.upcomingFar, BookingStatus.inWindow, BookingStatus.checkedIn};

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final loans = ref.watch(loansControllerProvider).value ?? [];
    final bookings = ref.watch(bookingsControllerProvider).value ?? [];
    // A room request a librarian hasn't approved (or has declined) isn't a booking yet.
    final upcoming = bookings.where((b) => _confirmed.contains(b.status)).firstOrNull;
    final recs = ref.watch(recommendationsProvider).value;

    final firstName = (auth.user?.name ?? '').split(' ').first;
    final greeting = loans.isNotEmpty ? 'Welcome back, $firstName' : 'Welcome, $firstName';

    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final secondary = text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(pageGutter(context)),
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(greeting, style: text.headlineSmall),
                    Text('Central Library', style: secondary),
                  ],
                ),
              ),
              const SizedBox(width: Space.s12),
              // The avatar is 40 dp; the 4 dp around it make the 48 dp touch target.
              Pressable(
                onTap: () => context.go('/profile'),
                borderRadius: BorderRadius.circular(24),
                semanticLabel: 'Profile',
                child: Padding(
                  padding: const EdgeInsets.all(Space.s4),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(
                      _initials(auth.user?.name ?? ''),
                      style: text.labelLarge!.copyWith(color: scheme.onPrimaryContainer),
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: Space.s20),
            Row(children: [
              Expanded(
                child: Pressable(
                  onTap: () => context.go('/search'),
                  child: const _QuickAction(icon: Icons.search, label: 'Search'),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Pressable(
                  onTap: () => context.go('/loans'),
                  child: const _QuickAction(icon: Icons.menu_book, label: 'My Loans'),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Pressable(
                  onTap: () => context.go('/bookings'),
                  child: const _QuickAction(icon: Icons.event, label: 'Bookings'),
                ),
              ),
            ]),
            const SizedBox(height: Space.s24),
            SectionHeader(title: 'Active loans', actionLabel: 'See all', onAction: () => context.go('/loans')),
            if (loans.isEmpty)
              Text('No active loans yet — search the catalog to borrow your first book.', style: secondary)
            else
              Consumer(builder: (context, ref, _) {
                final book = ref.watch(bookByIdProvider(loans.first.bookId)).value;
                if (book == null) return const SizedBox.shrink();
                return Card(
                  child: ListTile(
                    leading: BookCover(book: book, width: 40, height: 56),
                    title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('Due ${loans.first.dueDate.month}/${loans.first.dueDate.day}'),
                  ),
                );
              }),
            const SizedBox(height: Space.s24),
            SectionHeader(title: 'Upcoming bookings', actionLabel: 'See all', onAction: () => context.go('/bookings')),
            if (upcoming == null)
              Text('No bookings yet — reserve a seat or room to get started.', style: secondary)
            else
              Card(
                child: ListTile(
                  leading: const IconTile(icon: Icons.event_outlined),
                  title: Text(upcoming.resourceName),
                  subtitle: Text(upcoming.timeSlot),
                ),
              ),
            const SizedBox(height: Space.s24),
            SectionHeader(
              title: 'Recommended for you',
              leading: const Icon(Icons.auto_awesome, size: 16),
              actionLabel: 'See all',
              onAction: () => context.push('/recommendations'),
            ),
            if (recs != null) ...[
              Text(recs.sections.first.caption, style: text.labelSmall!.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: Space.s8),
              // A scrolling row of at most four covers, not a fixed-height list: a title
              // that wraps at a large text size makes the row taller instead of overflowing.
              FadeInOnce(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, b) in recs.sections.first.books.take(4).indexed) ...[
                        if (i > 0) const SizedBox(width: Space.s12),
                        SizedBox(
                          width: 104,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BookCover(book: b, width: 104, height: 140),
                              const SizedBox(height: Space.s8),
                              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One of the three shortcut tiles. The surface (fill, border, padding) is the
/// face of a `Pressable`, which draws the ripple over it.
class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: Space.s8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22, color: scheme.primary),
          const SizedBox(height: Space.s8),
          // One line that shrinks to the tile's width when a large text size needs
          // more than a third of a narrow phone, so a word never spills over the border.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: theme.textTheme.labelMedium),
          ),
        ],
      ),
    );
  }
}
