// lib/features/recommendations/recommendations_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import '../../core/ui/breakpoints.dart';
import '../../models/book.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/error_state.dart';
import '../../widgets/kit.dart';
import '../../widgets/pressable.dart';
import 'recommendation_repository.dart';

/// From this window width up the covers go three across; from [kExpandedWidth], four.
const _kThreeColumnWidth = 600.0;

/// A tile is this wide for every 1 high: a tall cover and room for a two-line title.
const _kTileAspect = 0.62;

int _columnsFor(double width) {
  if (width >= kExpandedWidth) return 4;
  if (width >= _kThreeColumnWidth) return 3;
  return 2;
}

class RecommendationsScreen extends ConsumerWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recs = ref.watch(recommendationsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final gutter = pageGutter(context);
    final columns = _columnsFor(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Recommended for You')),
      body: recs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ErrorState(
          title: "Couldn't load recommendations",
          onRetry: () => ref.invalidate(recommendationsProvider),
        ),
        // The scroll view spans the window; only the column inside it is capped.
        data: (data) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(gutter, Space.s16, gutter, Space.s24),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(data.note, style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant)),
                for (final section in data.sections) ...[
                  const SizedBox(height: Space.s24),
                  SectionHeader(title: section.title),
                  Text(section.caption, style: text.labelSmall!.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: Space.s12),
                  // Shrink-wrapped and not scrollable itself: the page scrolls.
                  GridView.count(
                    crossAxisCount: columns,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    mainAxisSpacing: Space.s16,
                    crossAxisSpacing: Space.s12,
                    childAspectRatio: _kTileAspect,
                    children: [for (final b in section.books) _CoverTile(book: b)],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One recommendation: the cover, filling what the title leaves, and the title
/// under it. The tile is the face of a [Pressable], which opens the book.
class _CoverTile extends StatelessWidget {
  const _CoverTile({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => context.push('/book/${book.id}'),
      borderRadius: BorderRadius.circular(Radii.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The tile's height is fixed by the grid, so a title that wraps at a
          // large text size takes its room from the cover, never overflows.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => BookCover(book: book, width: box.maxWidth, height: box.maxHeight),
            ),
          ),
          const SizedBox(height: Space.s8),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
