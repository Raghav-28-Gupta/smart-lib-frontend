// lib/core/theme/smartlib_tokens.dart
//
// The colours `ColorScheme` has no role for: the page canvas, the status colours
// (success and warning, each with a container for badges and panels) and the
// three book-cover tones. Everything else a screen needs comes from the
// `ColorScheme` in `smartlib_theme.dart`. Screens hold no hex values.

import 'package:flutter/material.dart';
import 'smartlib_theme.dart' show CoverPalette;

class SmartLibTokens extends ThemeExtension<SmartLibTokens> {
  const SmartLibTokens({
    required this.canvas,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.covers,
  });

  /// The page background behind cards (the scaffold's colour).
  final Color canvas;

  /// Status text and icons that say something went well, and the tint behind them.
  final Color success;
  final Color successContainer;

  /// Status text and icons that ask for attention, and the tint behind them.
  final Color warning;
  final Color warningContainer;

  /// Each [CoverPalette]'s tone: the cover's fill and the colour of its initial.
  /// Covers are content, not chrome.
  final Map<CoverPalette, ({Color bg, Color fg})> covers;

  static const SmartLibTokens light = SmartLibTokens(
    canvas: Color(0xFFFAF8F5),
    success: Color(0xFF2A6E47),
    successContainer: Color(0xFFE4F1E8),
    warning: Color(0xFF8A5A00),
    warningContainer: Color(0xFFFBF0D9),
    covers: {
      CoverPalette.accent: (bg: Color(0xFFF1DDD0), fg: Color(0xFF7A3418)),
      CoverPalette.accent2: (bg: Color(0xFFE1E6D6), fg: Color(0xFF3F4A32)),
      CoverPalette.neutral: (bg: Color(0xFFECE5DA), fg: Color(0xFF4A433B)),
    },
  );

  static const SmartLibTokens dark = SmartLibTokens(
    canvas: Color(0xFF151311),
    success: Color(0xFF7CC598),
    successContainer: Color(0xFF173324),
    warning: Color(0xFFE8B04B),
    warningContainer: Color(0xFF3A2C10),
    covers: {
      CoverPalette.accent: (bg: Color(0xFF3D2619), fg: Color(0xFFF6C9AE)),
      CoverPalette.accent2: (bg: Color(0xFF263021), fg: Color(0xFFC9D6B8)),
      CoverPalette.neutral: (bg: Color(0xFF2E2A26), fg: Color(0xFFD9D1C6)),
    },
  );

  /// The tokens of the theme around [context]; the light ones when it carries
  /// none (a bare `MaterialApp` in a test).
  static SmartLibTokens of(BuildContext context) => Theme.of(context).extension<SmartLibTokens>() ?? light;

  @override
  SmartLibTokens copyWith({
    Color? canvas,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Map<CoverPalette, ({Color bg, Color fg})>? covers,
  }) =>
      SmartLibTokens(
        canvas: canvas ?? this.canvas,
        success: success ?? this.success,
        successContainer: successContainer ?? this.successContainer,
        warning: warning ?? this.warning,
        warningContainer: warningContainer ?? this.warningContainer,
        covers: covers ?? this.covers,
      );

  /// Blends every colour, so the light/dark switch animates instead of jumping.
  @override
  SmartLibTokens lerp(ThemeExtension<SmartLibTokens>? other, double t) {
    if (other is! SmartLibTokens) return this;
    return SmartLibTokens(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      covers: {
        for (final palette in CoverPalette.values)
          palette: (
            bg: Color.lerp(covers[palette]!.bg, other.covers[palette]!.bg, t)!,
            fg: Color.lerp(covers[palette]!.fg, other.covers[palette]!.fg, t)!,
          ),
      },
    );
  }
}
