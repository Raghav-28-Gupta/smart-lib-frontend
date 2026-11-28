import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dimens.dart';
import 'auth_controller.dart';

enum _AuthMode { login, register }

/// The form is never wider than this, however wide the window.
const _kFormMaxWidth = 420.0;

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  _AuthMode mode = _AuthMode.login;
  final loginEmail = TextEditingController();
  final loginPassword = TextEditingController();
  final regName = TextEditingController();
  final regEmail = TextEditingController();
  final regPassword = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final notifier = ref.read(authControllerProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Space.s24, vertical: Space.s32),
            // Centred in the window, and at most 420 wide however wide it is.
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _kFormMaxWidth),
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
                    SegmentedButton<_AuthMode>(
                      segments: const [
                        ButtonSegment(value: _AuthMode.login, label: Text('Log in')),
                        ButtonSegment(value: _AuthMode.register, label: Text('Create account')),
                      ],
                      selected: {mode},
                      onSelectionChanged: (s) {
                        setState(() => mode = s.first);
                        notifier.clearValidation();
                      },
                    ),
                    if (auth.validationMessage != null) ...[
                      const SizedBox(height: Space.s16),
                      Container(
                        padding: const EdgeInsets.all(Space.s12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(Radii.md),
                        ),
                        child: Text(
                          auth.validationMessage!,
                          style: text.bodyMedium!.copyWith(color: scheme.onErrorContainer),
                        ),
                      ),
                    ],
                    const SizedBox(height: Space.s20),
                    if (mode == _AuthMode.login) ...[
                      TextField(
                          controller: loginEmail,
                          decoration: const InputDecoration(
                              labelText: 'Email', hintText: 'you@thapar.edu')),
                      const SizedBox(height: Space.s12),
                      TextField(
                          controller: loginPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Password', hintText: '••••••••')),
                      const SizedBox(height: Space.s20),
                      FilledButton(
                        onPressed: auth.submitting
                            ? null
                            : () =>
                                notifier.login(loginEmail.text, loginPassword.text),
                        child: auth.submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Log in'),
                      ),
                    ] else ...[
                      TextField(
                          controller: regName,
                          decoration: const InputDecoration(
                              labelText: 'Full name', hintText: 'Aditi Sharma')),
                      const SizedBox(height: Space.s12),
                      TextField(
                          controller: regEmail,
                          decoration: const InputDecoration(
                              labelText: 'Email', hintText: 'you@thapar.edu')),
                      const SizedBox(height: Space.s12),
                      TextField(
                          controller: regPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Password', hintText: '••••••••')),
                      const SizedBox(height: Space.s20),
                      FilledButton(
                        onPressed: auth.submitting
                            ? null
                            : () => notifier.register(
                                regName.text, regEmail.text, regPassword.text),
                        child: auth.submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Create account'),
                      ),
                    ],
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
