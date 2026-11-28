// lib/core/theme/theme_mode.dart
//
// Which look the student chose: follow the device (System), Light or Dark. The
// choice is remembered on the device, like the session token, and the same rule
// applies: storage that cannot be read or written must never throw. The app
// then simply starts on System.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the choice is kept between launches. Deliberately narrow, so tests can
/// substitute memory for the device storage.
abstract interface class ThemeModeStore {
  /// The stored choice, or [ThemeMode.system] when there is none.
  Future<ThemeMode> read();
  Future<void> write(ThemeMode mode);
}

/// Keeps the choice in SharedPreferences (local storage on the web) under
/// `smartlib.themeMode`, as `system`, `light` or `dark`. Anything else, or any
/// error, reads as [ThemeMode.system]; a failed write is dropped.
class PrefsThemeModeStore implements ThemeModeStore {
  PrefsThemeModeStore();

  static const _key = 'smartlib.themeMode';

  @override
  Future<ThemeMode> read() async {
    try {
      final stored = (await SharedPreferences.getInstance()).getString(_key);
      for (final mode in ThemeMode.values) {
        if (mode.name == stored) return mode;
      }
    } catch (e) {
      debugPrint('ThemeModeStore: could not read the stored choice: $e');
    }
    return ThemeMode.system;
  }

  @override
  Future<void> write(ThemeMode mode) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, mode.name);
    } catch (e) {
      debugPrint('ThemeModeStore: could not store the choice; it will not survive a relaunch: $e');
    }
  }
}

final themeModeStoreProvider = Provider<ThemeModeStore>((ref) => PrefsThemeModeStore());

/// The current choice. Starts on System, since storage is asynchronous, and
/// takes the stored choice when it arrives.
class ThemeModeController extends Notifier<ThemeMode> {
  // Bumped on every build and every choice. A stored value is applied only if
  // this is still what it was when its read began, so a choice made while the
  // read was in flight is never overwritten by the older stored one.
  int _version = 0;

  @override
  ThemeMode build() {
    _load(ref.read(themeModeStoreProvider), ++_version);
    return ThemeMode.system;
  }

  Future<void> _load(ThemeModeStore store, int version) async {
    final ThemeMode stored;
    try {
      stored = await store.read();
    } catch (e) {
      debugPrint('ThemeModeController: could not read the stored choice: $e');
      return;
    }
    if (!ref.mounted || version != _version) return;
    state = stored;
  }

  /// Switches at once, then remembers the choice. Never throws: if the choice
  /// cannot be stored it still holds for this session.
  Future<void> set(ThemeMode mode) async {
    final store = ref.read(themeModeStoreProvider);
    _version++;
    state = mode;
    try {
      await store.write(mode);
    } catch (e) {
      debugPrint('ThemeModeController: could not store the choice: $e');
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
