import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/dimens.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/theme/smartlib_tokens.dart';

import '../../support/contrast.dart';

/// The corner radius of a rounded-rectangle [shape].
BorderRadius _radiusOf(ShapeBorder? shape) => (shape! as RoundedRectangleBorder).borderRadius as BorderRadius;

/// The corner radius of an outlined field border.
BorderRadius _fieldRadius(InputBorder? border) => (border! as OutlineInputBorder).borderRadius;

BorderRadius _buttonRadius(ButtonStyle? style) => _radiusOf(style!.shape!.resolve({}));

void main() {
  final themes = {
    'light': buildSmartLibTheme(),
    'dark': buildSmartLibTheme(Brightness.dark),
  };

  test('light and dark schemes carry the spec hex values', () {
    final light = buildSmartLibTheme().colorScheme, dark = buildSmartLibTheme(Brightness.dark).colorScheme;
    expect(light.primary, const Color(0xFFB4532A));
    expect(dark.primary, const Color(0xFFE3966B));
    expect(light.surface, const Color(0xFFFFFFFF));
    expect(dark.surface, const Color(0xFF1F1C19));
    expect(light.onSurfaceVariant, const Color(0xFF6F6863));
    expect(light.secondaryContainer, light.primaryContainer); // one accent
    expect(buildSmartLibTheme().scaffoldBackgroundColor, const Color(0xFFFAF8F5));
    expect(buildSmartLibTheme(Brightness.dark).extension<SmartLibTokens>()!.canvas, const Color(0xFF151311));
  });

  test('the schemes know their brightness and keep every accent role on copper', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final s = theme.colorScheme;
      expect(s.brightness, name == 'light' ? Brightness.light : Brightness.dark, reason: name);
      expect(s.secondary, s.primary, reason: name);
      expect(s.onSecondary, s.onPrimary, reason: name);
      expect(s.secondaryContainer, s.primaryContainer, reason: name);
      expect(s.onSecondaryContainer, s.onPrimaryContainer, reason: name);
      expect(s.tertiary, s.primary, reason: name);
      expect(s.tertiaryContainer, s.primaryContainer, reason: name);
      expect(s.surfaceTint, Colors.transparent, reason: name);
      // Text reads onSurface on the page: light on dark in the dark theme.
      expect(theme.textTheme.bodyMedium!.color, s.onSurface, reason: name);
      expect(theme.textTheme.titleLarge!.color, s.onSurface, reason: name);
    }
  });

  test('every text/background pair meets AA in both themes', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final s = theme.colorScheme;
      final t = theme.extension<SmartLibTokens>()!;
      final atLeast45 = <String, (Color, Color)>{
        'onSurface/canvas': (s.onSurface, t.canvas),
        'onSurfaceVariant/canvas': (s.onSurfaceVariant, t.canvas),
        'onSurfaceVariant/surface': (s.onSurfaceVariant, s.surface),
        'onSurfaceVariant/surfaceContainerLow': (s.onSurfaceVariant, s.surfaceContainerLow),
        'primary/canvas': (s.primary, t.canvas),
        'primary/surface': (s.primary, s.surface),
        'onPrimary/primary': (s.onPrimary, s.primary),
        'onPrimaryContainer/primaryContainer': (s.onPrimaryContainer, s.primaryContainer),
        'error/surface': (s.error, s.surface),
        'onErrorContainer/errorContainer': (s.onErrorContainer, s.errorContainer),
        'error/errorContainer': (s.error, s.errorContainer),
        'success/surface': (t.success, s.surface),
        'success/successContainer': (t.success, t.successContainer),
        'warning/warningContainer': (t.warning, t.warningContainer),
      };
      for (final MapEntry(key: pair, value: (fg, bg)) in atLeast45.entries) {
        expect(contrastRatio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$pair in the $name theme');
      }
      expect(contrastRatio(s.outline, s.surface), greaterThanOrEqualTo(3.0), reason: 'outline/surface in the $name theme');
    }
  });

  test('buttons, fields, chips and segmented buttons use radius 12, cards 16, sheets and dialogs 28; no 999 px pills', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final md = BorderRadius.circular(12);
      expect(_buttonRadius(theme.filledButtonTheme.style), md, reason: 'filled $name');
      expect(_buttonRadius(theme.outlinedButtonTheme.style), md, reason: 'outlined $name');
      expect(_buttonRadius(theme.textButtonTheme.style), md, reason: 'text $name');
      final input = theme.inputDecorationTheme;
      for (final border in [input.border, input.enabledBorder, input.focusedBorder, input.errorBorder]) {
        expect(_fieldRadius(border), md, reason: 'field $name');
      }
      expect(_radiusOf(theme.chipTheme.shape), md, reason: 'chip $name');
      expect(_buttonRadius(theme.segmentedButtonTheme.style), md, reason: 'segmented $name');
      expect(_radiusOf(theme.cardTheme.shape), BorderRadius.circular(16), reason: 'card $name');
      expect(_radiusOf(theme.bottomSheetTheme.shape), const BorderRadius.vertical(top: Radius.circular(28)), reason: 'sheet $name');
      expect(_radiusOf(theme.dialogTheme.shape), BorderRadius.circular(28), reason: 'dialog $name');
    }
  });

  test('hover is a translucent state layer in both themes', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final hover = theme.hoverColor, onSurface = theme.colorScheme.onSurface;
      // About 8% of onSurface: Material's hover opacity, so it tints what it covers.
      expect(hover.a, closeTo(0.08, 0.01), reason: 'hover alpha in the $name theme');
      expect(hover.withValues(alpha: 1), onSurface, reason: 'hover colour in the $name theme');
      // Focus is a state layer too, and was already.
      expect(theme.focusColor.a, closeTo(0.12, 0.01), reason: 'focus alpha in the $name theme');
    }
  });

  test('buttons are 48 high, cards and fields carry the hairline and focus borders', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final s = theme.colorScheme;
      expect(theme.filledButtonTheme.style!.minimumSize!.resolve({}), const Size(64, 48), reason: name);
      expect(theme.outlinedButtonTheme.style!.minimumSize!.resolve({}), const Size(64, 48), reason: name);
      expect((theme.cardTheme.shape! as RoundedRectangleBorder).side, BorderSide(color: s.outlineVariant), reason: name);
      expect(theme.inputDecorationTheme.enabledBorder!.borderSide, BorderSide(color: s.outlineVariant), reason: name);
      expect(theme.inputDecorationTheme.focusedBorder!.borderSide, BorderSide(color: s.primary, width: 1.5), reason: name);
      expect(theme.inputDecorationTheme.errorBorder!.borderSide, BorderSide(color: s.error), reason: name);
    }
  });

  test('Fraunces on headlineSmall and titleLarge, Inter on body and labels', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final t = theme.textTheme;
      for (final (style, size, line) in [
        (t.headlineMedium!, 28.0, 36.0),
        (t.headlineSmall!, 24.0, 32.0),
        (t.titleLarge!, 20.0, 28.0),
      ]) {
        expect(style.fontFamily, 'Fraunces', reason: name);
        expect(style.fontWeight, FontWeight.w600, reason: name);
        expect(style.fontSize, size, reason: name);
        expect(style.height! * style.fontSize!, closeTo(line, 0.001), reason: name);
        expect(style.letterSpacing, closeTo(-0.005 * size, 0.0001), reason: name);
      }
      for (final style in [t.displayLarge!, t.displayMedium!, t.displaySmall!, t.headlineLarge!]) {
        expect(style.fontFamily, 'Fraunces', reason: name);
      }
      for (final (style, size, line, weight) in [
        (t.titleMedium!, 16.0, 24.0, FontWeight.w600),
        (t.titleSmall!, 14.0, 20.0, FontWeight.w600),
        (t.bodyLarge!, 16.0, 24.0, FontWeight.w400),
        (t.bodyMedium!, 14.0, 20.0, FontWeight.w400),
        (t.bodySmall!, 12.0, 16.0, FontWeight.w400),
        (t.labelLarge!, 14.0, 20.0, FontWeight.w600),
        (t.labelMedium!, 12.0, 16.0, FontWeight.w500),
        (t.labelSmall!, 11.0, 16.0, FontWeight.w500),
      ]) {
        expect(style.fontFamily, 'Inter', reason: name);
        expect(style.fontSize, size, reason: name);
        expect(style.height! * style.fontSize!, closeTo(line, 0.001), reason: name);
        expect(style.fontWeight, weight, reason: name);
      }
      expect(t.bodySmall!.color, theme.colorScheme.onSurfaceVariant, reason: name);
    }
  });

  test('coverColors maps each palette to its tone in both themes', () {
    final light = SmartLibTokens.light, dark = SmartLibTokens.dark;
    expect(coverColors(CoverPalette.accent, light), (bg: const Color(0xFFF1DDD0), fg: const Color(0xFF7A3418)));
    expect(coverColors(CoverPalette.accent2, light), (bg: const Color(0xFFE1E6D6), fg: const Color(0xFF3F4A32)));
    expect(coverColors(CoverPalette.neutral, light), (bg: const Color(0xFFECE5DA), fg: const Color(0xFF4A433B)));
    expect(coverColors(CoverPalette.accent, dark), (bg: const Color(0xFF3D2619), fg: const Color(0xFFF6C9AE)));
    expect(coverColors(CoverPalette.accent2, dark), (bg: const Color(0xFF263021), fg: const Color(0xFFC9D6B8)));
    expect(coverColors(CoverPalette.neutral, dark), (bg: const Color(0xFF2E2A26), fg: const Color(0xFFD9D1C6)));
    expect(themes['light']!.extension<SmartLibTokens>(), same(light));
    expect(themes['dark']!.extension<SmartLibTokens>(), same(dark));
  });

  test('the status tokens carry the spec hex values', () {
    final light = SmartLibTokens.light, dark = SmartLibTokens.dark;
    expect(light.canvas, const Color(0xFFFAF8F5));
    expect(light.success, const Color(0xFF2A6E47));
    expect(light.successContainer, const Color(0xFFE4F1E8));
    expect(light.warning, const Color(0xFF8A5A00));
    expect(light.warningContainer, const Color(0xFFFBF0D9));
    expect(dark.success, const Color(0xFF7CC598));
    expect(dark.successContainer, const Color(0xFF173324));
    expect(dark.warning, const Color(0xFFE8B04B));
    expect(dark.warningContainer, const Color(0xFF3A2C10));
  });

  test('the tokens lerp every colour, so the light/dark switch animates', () {
    final light = SmartLibTokens.light, dark = SmartLibTokens.dark;
    final start = light.lerp(dark, 0);
    final end = light.lerp(dark, 1);
    final mid = light.lerp(dark, 0.5);
    expect(start.canvas, light.canvas);
    expect(end.canvas, dark.canvas);
    expect(mid.canvas, Color.lerp(light.canvas, dark.canvas, 0.5));
    expect(mid.warningContainer, Color.lerp(light.warningContainer, dark.warningContainer, 0.5));
    expect(mid.covers[CoverPalette.accent2]!.bg, Color.lerp(light.covers[CoverPalette.accent2]!.bg, dark.covers[CoverPalette.accent2]!.bg, 0.5));
    expect(light.lerp(null, 0.5), same(light));
  });

  test('copyWith changes only what it is given', () {
    final changed = SmartLibTokens.light.copyWith(success: const Color(0xFF123456));
    expect(changed.success, const Color(0xFF123456));
    expect(changed.canvas, SmartLibTokens.light.canvas);
    expect(changed.covers, SmartLibTokens.light.covers);
  });

  testWidgets('SmartLibTokens.of reads the theme, and falls back to light without one', (tester) async {
    late SmartLibTokens inDark, inBare;
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(Brightness.dark),
      home: Builder(builder: (context) {
        inDark = SmartLibTokens.of(context);
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle();
    expect(inDark, same(SmartLibTokens.dark));
    // A new app, so the theme does not animate from the dark one.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        inBare = SmartLibTokens.of(context);
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle();
    expect(inBare, same(SmartLibTokens.light));
  });

  test('the spacing scale and radii are the spec values', () {
    expect(
      [Space.s4, Space.s8, Space.s12, Space.s16, Space.s20, Space.s24, Space.s32, Space.s40, Space.s48],
      [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 32.0, 40.0, 48.0],
    );
    expect([Radii.sm, Radii.md, Radii.lg, Radii.xl], [8.0, 12.0, 16.0, 28.0]);
  });

  test('the gap between two cards is one shared constant, 10', () {
    expect(Space.cardGap, 10.0);
  });

  testWidgets('a selected chip is copper-tinted and an unselected one is a surface with a hairline', (tester) async {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final s = theme.colorScheme;
      final chips = theme.chipTheme;
      expect(chips.backgroundColor, s.surface, reason: name);
      expect(chips.selectedColor, s.primaryContainer, reason: name);
      final side = chips.side! as WidgetStateBorderSide;
      expect(side.resolve({}), BorderSide(color: s.outlineVariant), reason: name);
      expect(side.resolve({WidgetState.selected}), BorderSide(color: s.primary), reason: name);

      // And on screen: the label of a selected chip reads onPrimaryContainer.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Column(children: [
            ChoiceChip(label: const Text('On'), selected: true, onSelected: (_) {}),
            ChoiceChip(label: const Text('Off'), selected: false, onSelected: (_) {}),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      Color? labelColor(String text) => tester
          .widget<DefaultTextStyle>(find.ancestor(of: find.text(text), matching: find.byType(DefaultTextStyle)).first)
          .style
          .color;
      expect(labelColor('On'), s.onPrimaryContainer, reason: name);
      expect(labelColor('Off'), s.onSurface, reason: name);
    }
  });
}
