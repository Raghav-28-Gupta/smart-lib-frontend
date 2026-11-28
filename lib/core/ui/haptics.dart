// lib/core/ui/haptics.dart
//
// A light tick on confirming actions and a selection click on choosing, wrapped
// around the callback a control already has: the haptic fires, then the
// unchanged callback runs once. A null callback stays null, so a disabled
// control stays disabled. Nothing is sent on web or Windows, and a platform
// that cannot vibrate is ignored: feedback is never worth an error.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool get _canVibrate => !kIsWeb && defaultTargetPlatform != TargetPlatform.windows;

void _tick(Future<void> Function() haptic) {
  if (!_canVibrate) return;
  try {
    // Not awaited: the action must not wait on the platform. A failure arrives
    // later as a failed future, which is dropped here.
    unawaited(haptic().catchError((Object _) {}));
  } catch (_) {
    // A failure thrown at once is dropped too.
  }
}

/// [action] preceded by a light impact, for a confirming action (Return, Renew,
/// Book, Send, Cancel). `null` for `null`.
VoidCallback? confirmHaptic(VoidCallback? action) {
  if (action == null) return null;
  return () {
    _tick(HapticFeedback.lightImpact);
    action();
  };
}

/// [action] preceded by a selection click, for choosing (a tab, a chip, a desk).
/// `null` for `null`.
VoidCallback? selectionHaptic(VoidCallback? action) {
  if (action == null) return null;
  return () {
    _tick(HapticFeedback.selectionClick);
    action();
  };
}

/// [selectionHaptic] for a callback that takes the chosen value, such as a
/// chip's `onSelected`. `null` for `null`.
ValueChanged<T>? selectionHapticValue<T>(ValueChanged<T>? action) {
  if (action == null) return null;
  return (value) {
    _tick(HapticFeedback.selectionClick);
    action(value);
  };
}
