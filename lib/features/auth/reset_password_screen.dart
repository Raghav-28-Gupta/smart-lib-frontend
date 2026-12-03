import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/dimens.dart';
import 'auth_controller.dart';
import 'auth_layout.dart';
import 'auth_repository.dart';

/// What the server says of a link it refuses, word for word. The page shows it
/// itself when the address has no token to send.
const kResetLinkInvalidMessage = 'This reset link has expired or was already used. Ask for a new one.';

/// The server's rule, which it counts in the same units as Dart's `String.length`.
const _minPasswordLength = 8;

enum _Stage { form, done, refused }

/// Where a student chooses a new password. The emailed link opens it as
/// `/reset-password?token=<raw>`, and [token] is that `token` exactly as the
/// router read it: it is sent as it is, never trimmed or decoded again. A link
/// with no token, or an empty one, has nothing to send, so it starts out as a
/// refused link.
///
/// The route must be reached by `go` or a link, never pushed (see `kOpenRoutes`).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.token});

  final String? token;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  late _Stage _stage;

  /// The server's answer once the password changed, or its refusal of the link,
  /// or [kResetLinkInvalidMessage] when there was no token.
  String _message = '';

  bool _changing = false;

  /// The failure to show above the form, if any (the network, or a field error
  /// the server named).
  String? _error;

  /// The client's own checks, under the fields. Set only on a tap of Change password.
  String? _passwordError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();
    final token = widget.token;
    if (token == null || token.isEmpty) {
      _stage = _Stage.refused;
      _message = kResetLinkInvalidMessage;
    } else {
      _stage = _Stage.form;
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    // The button is only redrawn off after this frame, so a second tap in the
    // same frame still gets here: refuse it. Two requests would make the first
    // succeed and the second answer "already used" over it.
    if (_changing) return;
    // The server counts the password as typed, spaces included: so does this.
    final password = _password.text;
    final tooShort = password.length < _minPasswordLength;
    final mismatch = _confirm.text != password;
    if (tooShort || mismatch) {
      setState(() {
        _passwordError = tooShort ? 'Password must be at least 8 characters' : null;
        _confirmError = mismatch ? "The passwords don't match" : null;
        _error = null;
      });
      return;
    }
    setState(() {
      _changing = true;
      _passwordError = null;
      _confirmError = null;
      _error = null;
    });
    // Read now, not after the answer: the request can take about a minute, the
    // student may leave this page meanwhile, and a closed screen's `ref` is
    // unusable. The controller itself lives as long as the app.
    final auth = ref.read(authControllerProvider.notifier);
    try {
      final message = await ref.read(authRepositoryProvider).resetPassword(widget.token!, password);
      // The password changed, so every session of this account is dead on the
      // server: end this device's too, whether or not this page is still open,
      // and only then say it is done.
      await auth.logOut();
      if (!mounted) return;
      setState(() {
        _stage = _Stage.done;
        _message = message;
      });
    } on ResetLinkRefused catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.refused;
        _message = e.message;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      // Whatever happened, even an error that is neither of those (which is not
      // caught here, so it is still reported): the button must not stay off.
      if (mounted) setState(() => _changing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return AuthLayout(
      children: [
        Text('Choose a new password', style: text.titleLarge),
        const SizedBox(height: Space.s16),
        ...switch (_stage) {
          _Stage.form => [
              if (_error != null) ...[
                AuthErrorBanner(message: _error!),
                const SizedBox(height: Space.s16),
              ],
              TextField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(labelText: 'New password', errorText: _passwordError),
              ),
              const SizedBox(height: Space.s12),
              TextField(
                controller: _confirm,
                obscureText: true,
                decoration: InputDecoration(labelText: 'Confirm new password', errorText: _confirmError),
              ),
              const SizedBox(height: Space.s20),
              FilledButton(
                onPressed: _changing ? null : _change,
                child: _changing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Change password'),
              ),
            ],
          _Stage.done => [
              Text(_message, style: text.bodyMedium),
              const SizedBox(height: Space.s24),
              // `go`, not a push: nothing sits under this page.
              FilledButton(
                onPressed: () => context.go('/login'),
                child: const Text('Log in'),
              ),
            ],
          _Stage.refused => [
              AuthErrorBanner(message: _message),
              const SizedBox(height: Space.s24),
              FilledButton(
                onPressed: () => context.go('/forgot-password'),
                child: const Text('Ask for a new link'),
              ),
            ],
        },
      ],
    );
  }
}
