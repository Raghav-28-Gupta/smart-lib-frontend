import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/dimens.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/models/book.dart';
import 'package:smartlib_frontend/widgets/book_cover.dart';

const _book = Book(
  id: 'b1', title: 'Clean Code', author: 'Robert C. Martin', genre: 'Software Eng.',
  description: 'd', totalCopies: 4, availableCopies: 2, waitlistCount: 0,
);

Widget _app(Widget cover, {double textScale = 1}) => MaterialApp(
      theme: buildSmartLibTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      // Top left, so the cover keeps the size it is given.
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: cover)),
    );

/// The corner radius the cover paints with.
BorderRadiusGeometry? _radius(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(BookCover), matching: find.byType(DecoratedBox)));
  return (box.decoration as BoxDecoration).borderRadius;
}

/// How big the initial's glyph is on screen: its natural text size, scaled by
/// whatever has shrunk the paragraph's box (a `FittedBox`). A paragraph given less
/// room than its text needs keeps a clamped box and draws the rest outside it, so
/// the box alone would hide an overflow.
Size _glyph(WidgetTester tester, Finder initial) {
  final paragraph = tester.renderObject<RenderParagraph>(initial);
  // The horizontal scale of the paragraph's transform to the screen (`getMaxScaleOnAxis`
  // would also weigh the z axis, which is never scaled and so always reads 1).
  final scale = paragraph.getTransformTo(null).entry(0, 0);
  return paragraph.textSize * scale;
}

void main() {
  testWidgets('a small cover uses radius 8 and a large one radius 12', (tester) async {
    for (final (width, height, radius) in [
      (40.0, 56.0, Radii.sm),
      (48.0, 64.0, Radii.sm),
      (63.0, 88.0, Radii.sm),
      // 64 dp is the first width that is not small.
      (64.0, 90.0, Radii.md),
      (120.0, 168.0, Radii.md),
    ]) {
      await tester.pumpWidget(_app(BookCover(book: _book, width: width, height: height)));
      expect(_radius(tester), BorderRadius.circular(radius), reason: '$width x $height');
    }
  });

  testWidgets('the initial never overflows at 2.0 text in a 40 x 56 cover', (tester) async {
    await tester.pumpWidget(_app(const BookCover(book: _book, width: 40, height: 56), textScale: 2));

    final cover = tester.getSize(find.byType(BookCover));
    expect(cover, const Size(40, 56));
    final glyph = _glyph(tester, find.text('C'));
    expect(glyph.width, lessThanOrEqualTo(cover.width));
    expect(glyph.height, lessThanOrEqualTo(cover.height));
    expect(tester.takeException(), isNull);
  });

  // It is a graphic, not reading text: the text size setting does not grow it.
  testWidgets('the initial is the same size at 1.0 and at 2.0 text', (tester) async {
    await tester.pumpWidget(_app(const BookCover(book: _book, width: 40, height: 56)));
    final normal = _glyph(tester, find.text('C'));

    await tester.pumpWidget(_app(const BookCover(book: _book, width: 40, height: 56), textScale: 2));
    expect(_glyph(tester, find.text('C')), normal);
  });

  testWidgets('a cover too small for the initial scales it down to fit', (tester) async {
    // 30 x 42 (the loan list's cover) leaves 14 x 26 inside its 8 dp padding.
    await tester.pumpWidget(_app(const BookCover(book: _book, width: 30, height: 42)));

    final cover = tester.getRect(find.byType(BookCover));
    final glyph = _glyph(tester, find.text('C'));
    expect(glyph.width, lessThanOrEqualTo(cover.width - 16));
    expect(glyph.height, lessThanOrEqualTo(cover.height - 16));
    expect(find.text('C'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
