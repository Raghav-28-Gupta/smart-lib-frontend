// lib/core/theme/motion.dart
//
// The motion tokens, the page transition and the one-shot fade. Nothing here
// repeats: every animation runs once and stops, so `pumpAndSettle()` returns.
// When the platform asks for reduced motion (`MediaQuery.disableAnimationsOf`)
// every duration is zero and the page transition is skipped.

import 'package:flutter/material.dart';

/// Durations and curves. Screens take every animation from here.
abstract final class Motion {
  /// Presses and colour changes.
  static const short = Duration(milliseconds: 150);

  /// Size changes, fades and toasts.
  static const medium = Duration(milliseconds: 250);

  /// Page transitions.
  static const long = Duration(milliseconds: 350);

  /// The new tab fading in.
  static const tab = Duration(milliseconds: 200);

  /// Things arriving.
  static const enter = Curves.easeOutCubic;

  /// Things leaving.
  static const exit = Curves.easeInCubic;

  /// [d], or [Duration.zero] when the platform asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : d;
}

/// A pushed screen fades in while sliding up a little (4% of its height), and
/// back down as it fades out on pop. The same curve runs both ways, so the exit
/// is the entrance in reverse. With reduced motion the page is returned as it
/// is.
///
/// Registered for every platform in `buildSmartLibTheme`.
class SmartLibPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmartLibPageTransitionsBuilder();

  // The durations need no reduce-motion branch (buildTransitions has its own):
  // under the platform's flag every AnimationController runs at 5% of its
  // duration, so a route takes 17.5 ms.
  @override
  Duration get transitionDuration => Motion.long;

  @override
  Duration get reverseTransitionDuration => Motion.long;

  static final _slide = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).chain(CurveTween(curve: Motion.enter));
  static final _fade = CurveTween(curve: Motion.enter);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return SlideTransition(
      position: animation.drive(_slide),
      child: FadeTransition(opacity: animation.drive(_fade), child: child),
    );
  }
}

/// Fades [child] in from nothing, once, when it is first built: a list that has
/// just arrived. Rebuilding it, or giving it a new child, does not fade again.
class FadeInOnce extends StatefulWidget {
  const FadeInOnce({super.key, required this.child});

  final Widget child;

  @override
  State<FadeInOnce> createState() => _FadeInOnceState();
}

class _FadeInOnceState extends State<FadeInOnce> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late final Animation<double> _opacity;

  // The duration depends on the reduce-motion setting, which is read from the
  // context, so the controller starts here (once) rather than in initState.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final controller = AnimationController(vsync: this, duration: Motion.of(context, Motion.medium));
    _controller = controller;
    _opacity = controller.drive(CurveTween(curve: Motion.enter));
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _opacity, child: widget.child);
}
