// lib/features/auth/splash_screen.dart
import 'package:flutter/material.dart';
import '../../core/theme/dimens.dart';

/// Shown while the startup session check runs.
///
/// Deliberately static -- no progress indicator, no repeating animation.
/// Widget tests boot the app and call pumpAndSettle while this is on screen,
/// and an indeterminate spinner never settles, so every one of them would
/// hang until timeout. The check is fast enough that a spinner would barely
/// show anyway. Styled like the login screen's wordmark (the same copper icon
/// and headline), on the theme's canvas, so the hand-off between the two
/// doesn't jump.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: Space.s8),
            Text('SmartLib', style: theme.textTheme.headlineMedium),
          ],
        ),
      ),
    );
  }
}
