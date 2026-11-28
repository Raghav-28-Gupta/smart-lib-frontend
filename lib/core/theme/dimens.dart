// lib/core/theme/dimens.dart
//
// The corner radii and the spacing scale, in logical pixels. Screens take every
// radius and gap from here, so the app keeps one rhythm.

/// Corner radii. Pills (a radius of half the height) are for the active-tab
/// indicator and the avatar only.
abstract final class Radii {
  /// Badges and small covers.
  static const sm = 8.0;

  /// Buttons, fields, chips, segmented buttons, toasts and covers.
  static const md = 12.0;

  /// Cards and panels.
  static const lg = 16.0;

  /// The top of a bottom sheet, and dialogs.
  static const xl = 28.0;
}

/// The spacing scale: padding, gaps and margins come from these steps. The page
/// gutter is 16 (24 from 600 dp up), a section gap 24, a section header to its
/// content 12, and the gap between cards 10.
abstract final class Space {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s40 = 40.0;
  static const s48 = 48.0;

  /// The gap between two cards of a list.
  static const cardGap = 10.0;
}
