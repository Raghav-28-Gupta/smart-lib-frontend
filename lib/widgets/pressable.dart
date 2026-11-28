// lib/widgets/pressable.dart
//
// The press feedback for a tappable card or tile: it scales to 0.98 while held,
// and a low-opacity ripple runs over it. It wraps an existing callback and adds
// nothing else.

import 'package:flutter/material.dart';

import '../core/theme/dimens.dart';
import '../core/theme/motion.dart';

/// Makes [child] a tappable surface: a button for screen readers, focusable from
/// the keyboard, scaling to 0.98 (over [Motion.short]) while pressed.
///
/// Focused from the keyboard (web and Windows), it draws a 2 dp ring in the
/// primary colour over its edge, on [borderRadius]. A touch draws no ring, and
/// takes it away from a focused surface.
///
/// The ripple is drawn over [child], so a child with an opaque surface of its own
/// (a card, a decorated container) does not hide it. [borderRadius] is the
/// surface's corner radius, which clips the ripple; it defaults to a card's 16.
/// The child is the face of the button, not a control of its own: taps on it go
/// to [onTap]. A `null` [onTap] makes the button disabled.
///
/// [semanticLabel], when given, is what a screen reader says in place of the
/// child's own text (for a control whose visible content is an icon or initials).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(Radii.lg)),
    this.semanticLabel,
  });

  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  static const _pressedScale = 0.98;
  static const _ringWidth = 2.0;

  bool _pressed = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_highlightModeChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_highlightModeChanged);
    super.dispose();
  }

  // A touch after a key (or a key after a touch) shows or hides the ring of a
  // surface that keeps its focus.
  void _highlightModeChanged(FocusHighlightMode mode) {
    if (_focused) setState(() {});
  }

  void _setPressed(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  void _setFocused(bool focused) {
    if (_focused != focused) setState(() => _focused = focused);
  }

  /// Focused, and the last input was a key: a keyboard user needs to see where they are.
  bool get _showsRing => _focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final label = widget.semanticLabel;
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      label: label,
      child: AnimatedScale(
        scale: _pressed && widget.onTap != null ? _pressedScale : 1.0,
        duration: Motion.of(context, Motion.short),
        curve: Motion.enter,
        // The focus ring, over the face and the ink. Always this box, ring or not, so
        // showing it never rebuilds the ink below (which holds the focus).
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: _showsRing
              ? BoxDecoration(border: Border.all(color: primary, width: _ringWidth), borderRadius: widget.borderRadius)
              : const BoxDecoration(),
          child: Stack(
            // The child sets the size, as it would without the ink.
            fit: StackFit.passthrough,
            children: [
              // A given label replaces what the child would say. The ink's own tap and
              // focus semantics stay, merged into this button.
              ExcludeSemantics(excluding: label != null, child: widget.child),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: widget.borderRadius,
                    onTap: widget.onTap,
                    // Down and up/cancel, not the ink's highlight callback, which can
                    // fire while the tree is being rebuilt.
                    onTapDown: (_) => _setPressed(true),
                    onTapUp: (_) => _setPressed(false),
                    onTapCancel: () => _setPressed(false),
                    onFocusChange: _setFocused,
                    splashColor: primary.withValues(alpha: 0.10),
                    highlightColor: primary.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
