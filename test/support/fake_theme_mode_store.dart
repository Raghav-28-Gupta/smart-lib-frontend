// test/support/fake_theme_mode_store.dart
import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:smartlib_frontend/core/theme/theme_mode.dart';

/// A theme-mode store backed by a field, so tests never reach the real
/// SharedPreferences. Pass the choice a "previous launch" left behind.
///
/// `read()` answers with the choice as it stood when it was called, even if
/// [readDelay] holds it back: a test sets [readDelay] to a `Completer`, calls
/// `set(...)` while the read is held, then completes it, to play the stored
/// choice arriving late.
class InMemoryThemeModeStore implements ThemeModeStore {
  InMemoryThemeModeStore([this.mode = ThemeMode.system]);

  /// What is stored now.
  ThemeMode mode;

  /// Every mode `write` was given, in order.
  final List<ThemeMode> writes = [];

  /// When set, `read()` waits for it before answering.
  Completer<void>? readDelay;

  @override
  Future<ThemeMode> read() async {
    final stored = mode;
    await readDelay?.future;
    return stored;
  }

  @override
  Future<void> write(ThemeMode mode) async {
    writes.add(mode);
    this.mode = mode;
  }
}
