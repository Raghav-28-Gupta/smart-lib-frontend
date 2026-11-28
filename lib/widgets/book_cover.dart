import 'package:flutter/material.dart';
import '../core/theme/dimens.dart';
import '../core/theme/smartlib_theme.dart';
import '../core/theme/smartlib_tokens.dart';
import '../models/book.dart';

/// A book's cover: its palette colour with the title's initial at the bottom left.
///
/// A small cover (under [_kSmallWidth] dp wide) has the small radius, 8, and a larger
/// one the cover radius, 12. The initial is a graphic, not reading text: it ignores
/// the text size setting, and scales down to fit when the cover leaves it too little
/// room, so it never overflows.
class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.book, required this.width, required this.height});
  final Book book;
  final double width;
  final double height;

  /// Narrower than this is a small cover.
  static const _kSmallWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    final colors = coverColors(book.coverPalette, SmartLibTokens.of(context));
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: width, height: height,
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(width < _kSmallWidth ? Radii.sm : Radii.md),
        ),
        alignment: Alignment.bottomLeft,
        padding: const EdgeInsets.all(8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(book.initial, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: colors.fg)),
        ),
      ),
    );
  }
}
