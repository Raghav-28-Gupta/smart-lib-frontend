import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import '../../core/theme/motion.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/haptics.dart';
import '../../models/book.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/loading_skeleton.dart';
import '../../widgets/pressable.dart';
import 'book_repository.dart';
import 'catalog_providers.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

/// The field mirrors [searchQueryProvider], which outlives this screen: a tab
/// switch disposes Search but keeps the query, so the field starts from it, and
/// "Clear search" empties the provider, so the field follows it.
class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _queryField =
      TextEditingController(text: ref.read(searchQueryProvider));

  @override
  void dispose() {
    _queryField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(searchQueryProvider, (_, next) {
      if (_queryField.text != next) {
        _queryField.value = TextEditingValue(
            text: next, selection: TextSelection.collapsed(offset: next.length));
      }
    });
    final results = ref.watch(searchResultsProvider);
    final activeGenre = ref.watch(activeGenreProvider);
    final query = ref.watch(searchQueryProvider);
    final gutter = pageGutter(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, Space.s8, gutter, Space.s12),
            child: TextField(
              controller: _queryField,
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'Title or author'),
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
            ),
          ),
          // A scrolling row, not a fixed-height list: a chip that grows with the
          // text size makes the row taller instead of clipping its label.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Row(
              children: [
                for (final (i, g) in kGenres.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.s8),
                  ChoiceChip(
                    label: Text(g),
                    selected: g == activeGenre,
                    onSelected: selectionHapticValue((_) =>
                        ref.read(activeGenreProvider.notifier).state = g),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.s8),
          Expanded(
            child: results.when(
              loading: () => ListView(
                padding: EdgeInsets.all(gutter),
                children: const [
                  LoadingSkeleton(height: 88, borderRadius: Radii.lg),
                  SizedBox(height: Space.cardGap),
                  LoadingSkeleton(height: 88, borderRadius: Radii.lg),
                ],
              ),
              error: (e, st) => ErrorState(
                title: "Couldn't load the catalog",
                onRetry: () => ref.invalidate(searchResultsProvider),
              ),
              data: (books) {
                if (books.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off,
                    title: 'No results',
                    body:
                        'Nothing matches "$query". Try a different title, author or genre.',
                    actionLabel: 'Clear search',
                    onAction: () {
                      ref.read(searchQueryProvider.notifier).state = '';
                      ref.read(activeGenreProvider.notifier).state = 'All';
                    },
                  );
                }
                return FadeInOnce(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: gutter, vertical: Space.s4),
                        child: Text(
                          '${books.length} ${books.length == 1 ? 'result' : 'results'}',
                          style: theme.textTheme.bodyMedium!
                              .copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                              gutter, Space.s8, gutter, gutter),
                          itemCount: books.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: Space.cardGap),
                          itemBuilder: (context, i) => _ResultCard(book: books[i]),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One search result: the cover, the title and author, and today's availability.
/// The card is the face of a [Pressable], which opens the book.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Always more than one word, so a line of text and not a badge.
    final availability = book.freeCopies > 0
        ? '${book.freeCopies} available'
        : (book.waitlistCount > 0
            ? '${book.waitlistCount} waiting'
            : 'Join waitlist');
    // Not a ListTile: its leading is capped at 56 dp high, and the cover is 64.
    // The Pressable is inside the Card, not around it: a Card is its own semantics
    // boundary, so a Pressable outside it would be an unnamed button beside a
    // separate text node. Inside, its button node carries the texts, as the old
    // ListTile did. It fills the Card, and its ripple has the Card's radius.
    return Card(
      margin: EdgeInsets.zero,
      child: Pressable(
        onTap: () => context.push('/book/${book.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Space.s12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BookCover(book: book, width: 48, height: 64),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title,
                        style: text.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Text(book.author,
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: Space.s4),
                    Text(availability, style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
