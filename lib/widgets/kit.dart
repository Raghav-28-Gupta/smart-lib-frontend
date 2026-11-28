// lib/widgets/kit.dart
//
// The small shared widgets the screens and the shell compose: a section header,
// a status badge, a tonal icon tile and the wide-layout content column. Colours
// come from the `ColorScheme` and `SmartLibTokens`; sizes from `Radii` and `Space`.

import 'package:flutter/material.dart';
import '../core/theme/dimens.dart';
import '../core/theme/smartlib_tokens.dart';
import '../core/ui/breakpoints.dart';

/// A section's heading: [title] in `titleSmall`, an optional [leading] widget
/// before it, and at the end a free [trailing] widget (for example
/// "Outstanding: ₹30") and an optional text-button action. An optional
/// [caption] sits 4 dp under the title, in `labelSmall` on `onSurfaceVariant`, so
/// it reads as part of the heading. It leaves 12 dp below it, the step between a
/// heading and its content.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.caption,
    this.leading,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final String? caption;
  final Widget? leading;

  /// The action's text. Without it there is no action button.
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = Semantics(
      header: true,
      child: Text(this.title, style: theme.textTheme.titleSmall),
    );
    // The caption belongs to the title, so it sits in the title's block: 4 dp under
    // it and lined up with it, however tall the action beside it is.
    final heading = caption == null
        ? title
        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            title,
            const SizedBox(height: Space.s4),
            Text(caption!, style: theme.textTheme.labelSmall!.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: _headingRow(heading),
    );
  }

  // A Wrap, not a Row, so a large text size cannot overflow it: on one line the
  // heading is at the start and the end group (trailing, action) at the end; when
  // they do not fit side by side, the end group drops to the next line, and its
  // own items do the same. Every part is given at most the header's width, so a
  // long text wraps inside it.
  Widget _headingRow(Widget heading) => SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          // At least 8 between the heading and the end group on one line.
          spacing: Space.s8,
          runSpacing: Space.s4,
          children: [
            if (leading == null)
              heading
            else
              Row(mainAxisSize: MainAxisSize.min, children: [
                leading!,
                const SizedBox(width: Space.s8),
                Flexible(child: heading),
              ]),
            if (trailing != null || actionLabel != null)
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (trailing != null) trailing!,
                  if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
                ],
              ),
          ],
        ),
      );
}

/// The tint a [StatusBadge] takes.
enum BadgeTone { neutral, accent, success, warning, error }

/// A short status label on a tinted rounded rectangle (radius 8, not a pill):
/// 8 dp either side, at least 24 dp high (it grows with the text size instead of
/// clipping). The [label] is shown exactly as given.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.tone});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = SmartLibTokens.of(context);
    final (fill, text) = switch (tone) {
      BadgeTone.neutral => (scheme.surfaceContainer, scheme.onSurfaceVariant),
      BadgeTone.accent => (scheme.primaryContainer, scheme.onPrimaryContainer),
      BadgeTone.success => (tokens.successContainer, tokens.success),
      BadgeTone.warning => (tokens.warningContainer, tokens.warning),
      BadgeTone.error => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: Space.s8),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(Radii.sm)),
      // Shrink to the label in both directions (a Center would fill any bounded
      // height); the minimum height above still centres the label vertically.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(label, style: theme.textTheme.labelMedium!.copyWith(color: text)),
      ),
    );
  }
}

/// A square [size] x [size] tile in `primaryContainer`, radius 12, holding [icon]
/// in `onPrimaryContainer` at 20.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(Radii.md)),
        child: Center(child: Icon(icon, size: 20, color: scheme.onPrimaryContainer)),
      ),
    );
  }
}

/// Centres [child] in a column at most [maxWidth] wide, but only from the
/// expanded breakpoint up; below it [child] has the full width. [child] always
/// fills the width it is given (exactly the cap when wider) and is laid out
/// loose in height, so a screen that must fill the height (a `Scaffold`, a scroll
/// view) does, and one that shrinks sits at the top.
///
/// The widget tree is the same at every width; only the cap changes. So a window
/// resized across the breakpoint keeps [child]'s `State` (scroll offset, typed
/// text) instead of rebuilding it.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isExpandedWidth(context) ? maxWidth : double.infinity),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
