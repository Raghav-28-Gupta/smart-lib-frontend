// lib/core/theme/smartlib_theme.dart
//
// The "Reading Room" theme: warm stone surfaces and one copper accent, Fraunces
// headings over Inter, in a light and a dark `ColorScheme`. `SmartLibTokens`
// carries what `ColorScheme` has no role for. Stock Material 3 widgets pick all
// of it up through the component themes below.

import 'package:flutter/material.dart';
import 'dimens.dart';
import 'motion.dart';
import 'smartlib_tokens.dart';

enum CoverPalette { accent, accent2, neutral }

({Color bg, Color fg}) coverColors(CoverPalette p, SmartLibTokens t) => t.covers[p]!;

/// Fraunces (bundled, weight 600) is the heading face; Inter (400/500/600) is
/// everything else. Both are declared in `pubspec.yaml`.
const _headingFont = 'Fraunces';
const _bodyFont = 'Inter';

// Secondary and tertiary mirror the primary four, so Material's own reads of
// `secondaryContainer` (the bar's indicator, selected chips) stay copper: the
// theme has one accent.
const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  surface: Color(0xFFFFFFFF),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF4F1EC),
  surfaceContainer: Color(0xFFEEEAE4),
  surfaceContainerHigh: Color(0xFFE7E2DA),
  surfaceContainerHighest: Color(0xFFE1DBD2),
  outlineVariant: Color(0xFFE7E0D8),
  outline: Color(0xFF8C8379),
  onSurface: Color(0xFF1C1917),
  onSurfaceVariant: Color(0xFF6F6863),
  primary: Color(0xFFB4532A),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFF6E7DE),
  onPrimaryContainer: Color(0xFF7A3418),
  secondary: Color(0xFFB4532A),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFF6E7DE),
  onSecondaryContainer: Color(0xFF7A3418),
  tertiary: Color(0xFFB4532A),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFF6E7DE),
  onTertiaryContainer: Color(0xFF7A3418),
  error: Color(0xFFB42318),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFDE8E6),
  onErrorContainer: Color(0xFF7A1A12),
  inverseSurface: Color(0xFF2A2623),
  onInverseSurface: Color(0xFFF4F1EC),
  inversePrimary: Color(0xFFE3966B),
  scrim: Color(0xFF1C1917),
  shadow: Color(0xFF000000),
  surfaceTint: Colors.transparent,
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  surface: Color(0xFF1F1C19),
  surfaceContainerLowest: Color(0xFF151311),
  surfaceContainerLow: Color(0xFF1A1715),
  surfaceContainer: Color(0xFF26221F),
  surfaceContainerHigh: Color(0xFF2E2A26),
  surfaceContainerHighest: Color(0xFF36312C),
  outlineVariant: Color(0xFF332E29),
  outline: Color(0xFF7D756C),
  onSurface: Color(0xFFF4F1EC),
  onSurfaceVariant: Color(0xFFA39C94),
  primary: Color(0xFFE3966B),
  onPrimary: Color(0xFF2A140A),
  primaryContainer: Color(0xFF3D2619),
  onPrimaryContainer: Color(0xFFF6C9AE),
  secondary: Color(0xFFE3966B),
  onSecondary: Color(0xFF2A140A),
  secondaryContainer: Color(0xFF3D2619),
  onSecondaryContainer: Color(0xFFF6C9AE),
  tertiary: Color(0xFFE3966B),
  onTertiary: Color(0xFF2A140A),
  tertiaryContainer: Color(0xFF3D2619),
  onTertiaryContainer: Color(0xFFF6C9AE),
  error: Color(0xFFF28B82),
  onError: Color(0xFF3B0A06),
  errorContainer: Color(0xFF4A1A16),
  onErrorContainer: Color(0xFFFDD9D5),
  inverseSurface: Color(0xFFF4F1EC),
  onInverseSurface: Color(0xFF1C1917),
  inversePrimary: Color(0xFFB4532A),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
  surfaceTint: Colors.transparent,
);

/// A Fraunces style: weight 600, letter-spacing -0.5% of the size. Only what the
/// design sets is given, so the colour and the rest come from Material's text
/// theme.
TextStyle _fraunces(double size, double line) => TextStyle(
      fontFamily: _headingFont,
      fontSize: size,
      height: line / size,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.005 * size,
    );

TextStyle _inter(double size, double line, FontWeight weight, {Color? color}) => TextStyle(
      fontFamily: _bodyFont,
      fontSize: size,
      height: line / size,
      fontWeight: weight,
      color: color,
    );

TextTheme _textTheme(ColorScheme scheme) => TextTheme(
      // Material's own sizes for the roles the design does not size.
      displayLarge: _fraunces(57, 64),
      displayMedium: _fraunces(45, 52),
      displaySmall: _fraunces(36, 44),
      headlineLarge: _fraunces(32, 40),
      headlineMedium: _fraunces(28, 36),
      headlineSmall: _fraunces(24, 32),
      titleLarge: _fraunces(20, 28),
      titleMedium: _inter(16, 24, FontWeight.w600),
      titleSmall: _inter(14, 20, FontWeight.w600),
      bodyLarge: _inter(16, 24, FontWeight.w400),
      bodyMedium: _inter(14, 20, FontWeight.w400),
      bodySmall: _inter(12, 16, FontWeight.w400, color: scheme.onSurfaceVariant),
      labelLarge: _inter(14, 20, FontWeight.w600),
      labelMedium: _inter(12, 16, FontWeight.w500),
      labelSmall: _inter(11, 16, FontWeight.w500),
    );

RoundedRectangleBorder _rounded(double radius, {BorderSide side = BorderSide.none}) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side);

/// The app's theme in [brightness]. Light unless asked otherwise.
ThemeData buildSmartLibTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final scheme = dark ? _darkScheme : _lightScheme;
  final tokens = dark ? SmartLibTokens.dark : SmartLibTokens.light;
  final text = _textTheme(scheme);
  final button = _rounded(Radii.md);

  OutlineInputBorder field(BorderSide side) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md), borderSide: side);
  final hairline = BorderSide(color: scheme.outlineVariant);

  // The selected state of a control that is copper-filled when on.
  Color? onlyWhenSelected(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) && !states.contains(WidgetState.disabled) ? scheme.primary : null;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: _bodyFont,
    textTheme: text,
    scaffoldBackgroundColor: tokens.canvas,
    splashFactory: InkRipple.splashFactory,
    // A translucent state layer (Material's 8% hover), so a hovered surface keeps
    // its content: InkWell paints this over whatever it covers.
    hoverColor: scheme.onSurface.withValues(alpha: 0.08),
    focusColor: scheme.primary.withValues(alpha: 0.12),
    // One transition for every pushed screen, on every platform: a fade with a
    // small upward slide.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {for (final platform in TargetPlatform.values) platform: const SmartLibPageTransitionsBuilder()},
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: tokens.canvas,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge!.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: _rounded(Radii.lg, side: hairline),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: button,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: Space.s20),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        shape: button,
        side: hairline,
        minimumSize: const Size(64, 48),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: scheme.primary, shape: button),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: field(hairline),
      enabledBorder: field(hairline),
      focusedBorder: field(BorderSide(color: scheme.primary, width: 1.5)),
      errorBorder: field(BorderSide(color: scheme.error)),
      focusedErrorBorder: field(BorderSide(color: scheme.error, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.s16, vertical: 14),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    chipTheme: ChipThemeData(
      shape: _rounded(Radii.md),
      backgroundColor: scheme.surface,
      selectedColor: scheme.primaryContainer,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(color: states.contains(WidgetState.selected) ? scheme.primary : scheme.outlineVariant),
      ),
      labelStyle: text.labelMedium!.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : scheme.onSurface,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: button,
        selectedBackgroundColor: scheme.primaryContainer,
        selectedForegroundColor: scheme.onPrimaryContainer,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? text.labelMedium!.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurface)
            : text.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: tokens.canvas,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelType: NavigationRailLabelType.all,
      minWidth: 84,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      modalBackgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl))),
      clipBehavior: Clip.antiAlias,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      modalBarrierColor: scheme.scrim.withValues(alpha: dark ? 0.55 : 0.38),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: _rounded(Radii.xl),
      titleTextStyle: text.titleLarge!.copyWith(color: scheme.onSurface),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: scheme.inverseSurface, borderRadius: BorderRadius.circular(Radii.sm)),
      textStyle: text.bodySmall!.copyWith(color: scheme.onInverseSurface),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainer,
      circularTrackColor: scheme.surfaceContainer,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(onlyWhenSelected),
      checkColor: WidgetStatePropertyAll(scheme.onPrimary),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith(onlyWhenSelected)),
    extensions: [tokens],
  );
}
