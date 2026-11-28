import 'package:flutter/material.dart';
import '../core/theme/dimens.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(child: Padding(
      padding: const EdgeInsets.all(Space.s32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // The icon sits in a tinted circle. ErrorState draws the same one.
        SizedBox.square(
          dimension: 64,
          child: DecoratedBox(
            decoration: BoxDecoration(color: scheme.surfaceContainer, shape: BoxShape.circle),
            child: Center(child: Icon(icon, size: 28, color: scheme.onSurfaceVariant)),
          ),
        ),
        const SizedBox(height: Space.s16),
        Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
        if (body != null) ...[
          const SizedBox(height: Space.s8),
          Text(body!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ],
        if (actionLabel != null) ...[
          const SizedBox(height: Space.s20),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ]),
    ));
  }
}
