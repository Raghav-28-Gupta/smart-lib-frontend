// test/core/theme/theme_mode_test.dart
import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlib_frontend/core/theme/theme_mode.dart';
import '../../support/fake_theme_mode_store.dart';
import '../../support/mock_overrides.dart';

class _ThrowingThemeModeStore implements ThemeModeStore {
  @override
  Future<ThemeMode> read() => Future.error(StateError('storage is unavailable'));

  @override
  Future<void> write(ThemeMode mode) => Future.error(StateError('storage is unavailable'));
}

ProviderContainer _container(ThemeModeStore store) {
  final container = ProviderContainer(overrides: mockRepositoryOverrides(themeMode: store));
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('PrefsThemeModeStore reads dark, falls back to system on an unknown value, writes the wire name', () async {
    SharedPreferences.setMockInitialValues({'smartlib.themeMode': 'dark'});
    expect(await PrefsThemeModeStore().read(), ThemeMode.dark);
    SharedPreferences.setMockInitialValues({'smartlib.themeMode': 'sepia'});
    expect(await PrefsThemeModeStore().read(), ThemeMode.system);
    await PrefsThemeModeStore().write(ThemeMode.light);
    expect((await SharedPreferences.getInstance()).getString('smartlib.themeMode'), 'light');
  });

  test('PrefsThemeModeStore reads System when nothing is stored or the stored value is not text', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await PrefsThemeModeStore().read(), ThemeMode.system);
    // getString throws a TypeError on a value of another type; that must not escape.
    SharedPreferences.setMockInitialValues({'smartlib.themeMode': 7});
    expect(await PrefsThemeModeStore().read(), ThemeMode.system);
  });

  test('starts on System, then takes the stored choice', () async {
    final container = _container(InMemoryThemeModeStore(ThemeMode.dark));
    expect(container.read(themeModeProvider), ThemeMode.system);
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('starts on the choice read before launch, and no later read replaces it', () async {
    // The store now says Light, so a second read would show up as Light.
    final container = ProviderContainer(overrides: [
      ...mockRepositoryOverrides(themeMode: InMemoryThemeModeStore(ThemeMode.light)),
      launchThemeModeProvider.overrideWithValue(ThemeMode.dark),
    ]);
    addTearDown(container.dispose);
    expect(container.read(themeModeProvider), ThemeMode.dark, reason: 'the first frame already has it');
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('readThemeModeForLaunch gives the stored choice, or null when the store fails or is too slow', () async {
    expect(await readThemeModeForLaunch(InMemoryThemeModeStore(ThemeMode.dark)), ThemeMode.dark);
    expect(await readThemeModeForLaunch(_ThrowingThemeModeStore()), isNull);
    final slow = InMemoryThemeModeStore(ThemeMode.dark)..readDelay = Completer<void>();
    expect(await readThemeModeForLaunch(slow, timeout: const Duration(milliseconds: 10)), isNull);
  });

  test('choosing a mode updates the state at once, then writes it', () async {
    final store = InMemoryThemeModeStore();
    final container = _container(store);
    await pumpEventQueue();

    final done = container.read(themeModeProvider.notifier).set(ThemeMode.light);
    expect(container.read(themeModeProvider), ThemeMode.light, reason: 'the switch must not wait for storage');
    await done;
    expect(store.writes, [ThemeMode.light]);
  });

  test('a store that throws on read and write leaves System and never throws', () async {
    final container = _container(_ThrowingThemeModeStore());
    expect(container.read(themeModeProvider), ThemeMode.system);
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.system);

    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    // The choice still holds for this session, though it could not be remembered.
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('a choice made before the stored one loads is not overwritten by it', () async {
    // Review focus 1: the store holds dark but is slow to answer. The student picks Light first.
    final store = InMemoryThemeModeStore(ThemeMode.dark)..readDelay = Completer<void>();
    final container = _container(store);
    expect(container.read(themeModeProvider), ThemeMode.system); // starts the held read

    await container.read(themeModeProvider.notifier).set(ThemeMode.light);
    store.readDelay!.complete(); // the stored "dark" arrives now
    await pumpEventQueue();

    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(store.mode, ThemeMode.light);
  });
}
