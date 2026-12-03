import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import 'auth_layout.dart';
import 'auth_repository.dart';

/// Where a student who forgot their password asks for a reset link. The server
/// answers the same whether or not an account uses the email, and the screen
/// shows that answer as it is. [initialEmail] is what they had typed on the
/// login screen.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;

  /// The refusal or failure to show above the field, if any.
  String? _error;

  /// The server's answer once a link was asked for. Set, it replaces the form.
  String? _sentMessage;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // The button is only redrawn off after this frame, so a second tap in the
    // same frame still gets here: refuse it, or two links would be sent.
    if (_sending) return;
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final message = await ref.read(authRepositoryProvider).requestPasswordReset(email);
      if (!mounted) return;
      setState(() => _sentMessage = message);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      // Whatever happened, even an error that is not an AuthException (which is
      // not caught here, so it is still reported): the button must not stay off.
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Returns to the page underneath (the login screen that pushed this one) and
  /// completes the push's future. Opened directly (a link, a typed address) there
  /// is nothing underneath: goes to /login.
  void _backToLogin() => context.canPop() ? context.pop() : context.go('/login');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final sent = _sentMessage;

    return AuthLayout(
      children: [
        Text('Reset your password', style: text.titleLarge),
        const SizedBox(height: Space.s8),
        if (sent != null) ...[
          Text(sent, style: text.bodyMedium),
          const SizedBox(height: Space.s24),
          FilledButton(
            onPressed: _backToLogin,
            child: const Text('Back to log in'),
          ),
        ] else ...[
          Text(
            "Enter the email you log in with, and we'll send you a link to choose a new password.",
            style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (_error != null) ...[
            const SizedBox(height: Space.s16),
            AuthErrorBanner(message: _error!),
          ],
          const SizedBox(height: Space.s20),
          TextField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email', hintText: 'you@thapar.edu'),
          ),
          const SizedBox(height: Space.s20),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Send link'),
          ),
          const SizedBox(height: Space.s8),
          TextButton(
            onPressed: _backToLogin,
            child: const Text('Back to log in'),
          ),
        ],
      ],
    );
  }
}
