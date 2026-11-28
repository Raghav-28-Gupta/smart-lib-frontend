// lib/features/profile/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dimens.dart';
import '../../core/theme/smartlib_tokens.dart';
import '../../core/theme/theme_mode.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/ui_controller.dart';
import '../../models/profile_reliability.dart';
import '../../widgets/error_state.dart';
import '../../widgets/kit.dart';
import '../../widgets/reliability_ring.dart';
import '../auth/auth_controller.dart';
import 'profile_repository.dart';

/// The reliability ring's diameter at the default text size.
const _kRingSize = 120.0;

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final profile = ref.watch(profileProvider);
    final themeMode = ref.watch(themeModeProvider);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    // A segment's label is one line that shrinks to its segment when a large text
    // size needs more room, so a word never wraps in the middle.
    Widget segmentLabel(String label) => FittedBox(fit: BoxFit.scaleDown, child: Text(label));

    // Log out, as before, is there once the profile has loaded (not while it loads
    // or when it fails).
    final loaded = profile.when(data: (_) => true, loading: () => false, error: (_, __) => false);

    // The header (from the signed-in user) and the theme switch do not depend on the
    // profile, so a student whose profile cannot load can still change the look.
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: EdgeInsets.all(pageGutter(context)),
        children: [
          Row(children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              // The initials are a graphic: they shrink to the circle at a large text size.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _initials(auth.user?.name ?? ''),
                  style: text.titleLarge!.copyWith(color: scheme.onPrimaryContainer),
                ),
              ),
            ),
            const SizedBox(width: Space.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(auth.user?.name ?? '', style: text.titleLarge),
                  const SizedBox(height: Space.s4),
                  Text('${auth.user?.roll ?? ''} · ${auth.user?.email ?? ''}', style: text.bodySmall),
                ],
              ),
            ),
          ]),
          const SizedBox(height: Space.s24),
          profile.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: Space.s48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, st) => ErrorState(
              title: "Couldn't load your profile",
              onRetry: () => ref.invalidate(profileProvider),
            ),
            data: (p) => _ReliabilityCard(
              reliability: p,
              onHowItWorks: () => ref.read(uiControllerProvider.notifier).showReliabilityInfo(),
            ),
          ),
          const SizedBox(height: Space.s24),
          const SectionHeader(title: 'Appearance'),
          SegmentedButton<ThemeMode>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_outlined),
                label: segmentLabel('System'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode_outlined),
                label: segmentLabel('Light'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode_outlined),
                label: segmentLabel('Dark'),
              ),
            ],
            selected: {themeMode},
            onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
          ),
          if (loaded) ...[
            const SizedBox(height: Space.s24),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
              ),
              onPressed: () => ref.read(authControllerProvider.notifier).logOut(),
              child: const Text('Log out'),
            ),
          ],
        ],
      ),
    );
  }
}

/// The student's reliability: the ring, what it means, the recent activity dots
/// and the link to how it works, all in one card.
class _ReliabilityCard extends StatelessWidget {
  const _ReliabilityCard({required this.reliability, required this.onHowItWorks});

  final ProfileReliability reliability;
  final VoidCallback onHowItWorks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = SmartLibTokens.of(context);
    final p = reliability;
    // The tier is written inside the ring, so the ring grows with the text size
    // (to twice its size at most) instead of the label spilling out of it.
    final ringSize = MediaQuery.textScalerOf(context).scale(_kRingSize).clamp(_kRingSize, 2 * _kRingSize).toDouble();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: ReliabilityRing(fraction: p.ringFraction, centerLabel: p.tier, size: ringSize)),
            const SizedBox(height: Space.s12),
            Text(p.note, textAlign: TextAlign.center, style: text.bodyMedium),
            if (p.history.isNotEmpty) ...[
              const SizedBox(height: Space.s16),
              // A Wrap, so a long history drops to a second row instead of overflowing.
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  for (final (i, h) in p.history.indexed)
                    Container(
                      key: ValueKey('activityDot$i'),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: h == ActivityDot.ok ? tokens.success : scheme.outline,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Space.s8),
              Text(
                'Recent activity',
                textAlign: TextAlign.center,
                style: text.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: Space.s8),
            Center(
              child: TextButton(
                onPressed: onHowItWorks,
                child: const Text('How reliability works'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
