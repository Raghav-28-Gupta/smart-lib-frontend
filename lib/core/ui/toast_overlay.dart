import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/dimens.dart';
import '../theme/motion.dart';
import 'breakpoints.dart';
import 'ui_controller.dart';

/// A [MaterialApp.builder] that layers the toast above every route.
///
/// The book detail and booking flow screens are pushed over the tab shell, so
/// a host inside the shell sat underneath them and their toasts never showed.
Widget withToasts(BuildContext context, Widget? child) =>
    Stack(fit: StackFit.expand, children: [child ?? const SizedBox.shrink(), const ToastHost()]);

class ToastHost extends ConsumerStatefulWidget {
  const ToastHost({super.key});
  @override
  ConsumerState<ToastHost> createState() => _ToastHostState();
}

/// How far a toast rises as it arrives, and the widest it grows in a wide window.
const _rise = 8.0;
const _maxWidth = 420.0;

/// The tab shell's NavigationBar height (set by the theme), which a toast clears.
const _barHeight = 72.0;

class _ToastHostState extends ConsumerState<ToastHost> {
  Timer? _timer;

  // The 2.4 s start when the message does, not on every build: a resize or a
  // theme change rebuilds the toast and must not keep it up longer.
  @override
  void initState() {
    super.initState();
    ref.listenManual<String?>(uiControllerProvider.select((s) => s.toast), (_, toast) {
      _timer?.cancel();
      if (toast == null) return;
      _timer = Timer(const Duration(milliseconds: 2400), () {
        if (mounted) ref.read(uiControllerProvider.notifier).clearToast();
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toast = ref.watch(uiControllerProvider.select((s) => s.toast));
    if (toast == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(Radii.md);
    // Keyed on the message, so a new message arrives afresh. It has no action, so
    // taps go through it: at a large text size a sheet's button can sit where it shows.
    final card = IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(toast),
        tween: Tween(begin: 0, end: 1),
        duration: Motion.of(context, Motion.medium),
        curve: Motion.enter,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, _rise * (1 - t)), child: child),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [BoxShadow(color: scheme.shadow.withValues(alpha: 0.2), blurRadius: 16, offset: const Offset(0, 4))],
          ),
          child: Material(
            color: scheme.inverseSurface,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s16, vertical: Space.s12),
              child: Text(
                toast,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium!.copyWith(color: scheme.onInverseSurface),
              ),
            ),
          ),
        ),
      ),
    );

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    if (isExpandedWidth(context)) {
      // Wide window: no bar to clear. A box of at most 420, centred.
      return Positioned(
        bottom: bottomInset + Space.s24,
        left: 0,
        right: 0,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _maxWidth), child: card),
        ),
      );
    }
    // Phone: clear of the tab shell's NavigationBar (72 high) -- the host sits
    // above every route now, not inside the shell's body.
    return Positioned(bottom: bottomInset + _barHeight + Space.s12, left: Space.s16, right: Space.s16, child: card);
  }
}
