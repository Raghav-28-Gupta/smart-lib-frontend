// lib/widgets/growing_body.dart
//
// The body of a card that gains or loses a line (a renewal confirmed, a dispute
// opened or answered): its height changes smoothly instead of jumping.

import 'package:flutter/material.dart';
import '../core/theme/motion.dart';

/// [child] in an [AnimatedSize] of [Motion.medium] that keeps its top edge still,
/// so a card grows downwards.
///
/// With reduced motion ([Motion.of] gives a zero duration) there is no
/// [AnimatedSize] at all and the body changes size at once. A zero duration is
/// not an option: `AnimatedSize` restarts its animation from inside its own layout
/// when the child's size changes, which with a zero duration finishes
/// synchronously and marks the render object dirty while it is being laid out (an
/// assertion in debug builds).
class GrowingBody extends StatelessWidget {
  const GrowingBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context, Motion.medium);
    if (duration == Duration.zero) return child;
    return AnimatedSize(
      duration: duration,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
