import 'package:flutter/material.dart';
import '../core/theme/dimens.dart';

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.title, this.body = 'Check your connection and try again.', required this.onRetry});
  final String title;
  final String body;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(child: Padding(
      padding: const EdgeInsets.all(Space.s32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // The same tinted circle as EmptyState.
        SizedBox.square(
          dimension: 64,
          child: DecoratedBox(
            decoration: BoxDecoration(color: scheme.surfaceContainer, shape: BoxShape.circle),
            child: Center(child: Icon(Icons.error_outline, size: 28, color: scheme.onSurfaceVariant)),
          ),
        ),
        const SizedBox(height: Space.s16),
        Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: Space.s8),
        Text(body, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: Space.s20),
        // Tonal: still an OutlinedButton, filled with the primary's container and no outline.
        OutlinedButton(
          onPressed: onRetry,
          style: OutlinedButton.styleFrom(
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            side: BorderSide.none,
          ),
          child: const Text('Retry'),
        ),
      ]),
    ));
  }
}
