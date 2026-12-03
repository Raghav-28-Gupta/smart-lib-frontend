import 'package:flutter/material.dart';
import '../../core/theme/dimens.dart';

/// The form is never wider than this, however wide the window.
const kAuthFormMaxWidth = 420.0;

/// The error box of the auth screens: [message] in the error colours. It is a
/// live region, so a screen reader announces an error when it appears.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Space.s12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Text(
          message,
          style: theme.textTheme.bodyMedium!.copyWith(color: scheme.onErrorContainer),
        ),
      ),
    );
  }
}

/// The frame of the login screen: the brand header above [children], centred in
/// the window and at most [kAuthFormMaxWidth] wide. The login screen and the
/// password-reset screens put their own content in [children].
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Space.s24, vertical: Space.s32),
            // Centred in the window, and at most kAuthFormMaxWidth wide however wide it is.
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kAuthFormMaxWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.menu_book, size: 48, color: scheme.primary),
                    const SizedBox(height: Space.s8),
                    Text('SmartLib', style: text.headlineMedium, textAlign: TextAlign.center),
                    const SizedBox(height: Space.s4),
                    Text('Central Library · Thapar Institute',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: Space.s24),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
