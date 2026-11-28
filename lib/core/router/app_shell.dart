// lib/core/router/app_shell.dart
//
// The tab shell around Home, Search, Loans, Bookings and Profile. Below 840 dp it
// is the phone layout: the tab screen above a docked NavigationBar. From 840 dp up
// a NavigationRail stands at the side and the screen sits in a centred column of
// at most 720 dp. Either way the new tab fades in over 200 ms (at once under
// reduce motion); the old one is gone at once, because the tab pages have no
// transition of their own (see the tab routes in `app_router.dart`).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/kit.dart';
import '../theme/dimens.dart';
import '../theme/motion.dart';
import '../ui/breakpoints.dart';
import '../ui/confirm_dialog.dart';
import '../ui/haptics.dart';

/// One tab: where it goes, what it is called, and its two icons.
typedef ShellTab = ({String path, String label, IconData icon, IconData selectedIcon});

/// The tabs, in the order the bar and the rail list them.
const kTabs = <ShellTab>[
  (path: '/home', label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
  (path: '/search', label: 'Search', icon: Icons.search, selectedIcon: Icons.search),
  (path: '/loans', label: 'Loans', icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book),
  (path: '/bookings', label: 'Bookings', icon: Icons.event_outlined, selectedIcon: Icons.event),
  (path: '/profile', label: 'Profile', icon: Icons.person_outline, selectedIcon: Icons.person),
];

/// The shell route's builder target: [child] is the current tab's navigator and
/// [location] the matched tab path.
///
/// The widget tree is the same at every width (the rail and its divider come and
/// go beside the keyed content), so a window resized across 840 dp keeps the open
/// tab's `State` (scroll position, typed text) and the dialog host, instead of
/// rebuilding them.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  // The key that lets the content keep its element while the rail appears or goes.
  static const _contentKey = ValueKey('shell-content');

  // Full opacity at the start: the first tab is simply there, and only a change
  // of tab fades.
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.tab, value: 1);
  late final Animation<double> _fade = _controller.drive(CurveTween(curve: Motion.enter));

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location == oldWidget.location) return;
    if (Motion.of(context, Motion.tab) == Duration.zero) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) => selectionHaptic(() => context.go(kTabs[index].path))?.call();

  @override
  Widget build(BuildContext context) {
    final expanded = isExpandedWidth(context);
    // An unknown location reads as the first tab.
    final index = kTabs.indexWhere((tab) => tab.path == widget.location).clamp(0, kTabs.length - 1);
    // The child is never re-keyed: a new tab is a new page of the same navigator.
    final content = ContentWidth(child: FadeTransition(opacity: _fade, child: widget.child));

    return Scaffold(
      // Toasts are mounted at the app root (main.dart), above every route.
      body: Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (expanded) ...[
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: _select,
                  leading: const _RailLogo(),
                  // A window both wide and short: the destinations scroll under the
                  // mark instead of overflowing it.
                  scrollable: true,
                  destinations: [
                    for (final tab in kTabs)
                      NavigationRailDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: Text(tab.label)),
                  ],
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(key: _contentKey, child: content),
            ],
          ),
          const ConfirmDialogHost(),
        ],
      ),
      bottomNavigationBar: expanded
          ? null
          // The bar's top hairline, painted over its top edge so the bar stays 72
          // high (the toast clears exactly that).
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
              child: NavigationBar(
                selectedIndex: index,
                onDestinationSelected: _select,
                destinations: [
                  for (final tab in kTabs)
                    NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: tab.label),
                ],
              ),
            ),
    );
  }
}

/// The mark above the rail's destinations: a 40 dp copper tile with a book. It is
/// decoration, so a screen reader skips it (and it carries no letter, which would
/// be a new string to read).
class _RailLogo extends StatelessWidget {
  const _RailLogo();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: Space.s16, bottom: Space.s8),
        child: SizedBox.square(
          dimension: 40,
          child: DecoratedBox(
            decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(Radii.md)),
            child: Center(child: Icon(Icons.menu_book, size: 20, color: scheme.onPrimary)),
          ),
        ),
      ),
    );
  }
}
