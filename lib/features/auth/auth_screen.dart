import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import 'auth_controller.dart';
import 'auth_layout.dart';

enum _AuthMode { login, register }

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

    // The brand header, the centring and the kAuthFormMaxWidth cap are AuthLayout's.
    return AuthLayout(
      children: [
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
          AuthErrorBanner(message: auth.validationMessage!),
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
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              // Pushed, so Android's back returns here; the email goes in `extra`,
              // never in the URL.
              onPressed: () => context.push('/forgot-password', extra: loginEmail.text.trim()),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: Space.s8),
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
    );
  }
}
