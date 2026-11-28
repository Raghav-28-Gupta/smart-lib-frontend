// test/features/recommendations/recommendations_screen_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smartlib_frontend/core/theme/dimens.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/catalog/book_repository.dart';
import 'package:smartlib_frontend/features/recommendations/recommendation_repository.dart';
import 'package:smartlib_frontend/features/recommendations/recommendations_screen.dart';
import 'package:smartlib_frontend/widgets/book_cover.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import 'package:smartlib_frontend/widgets/pressable.dart';
import '../../support/mock_overrides.dart';

void main() {
  testWidgets('a fresh user (no loans) sees the popular-right-now copy and sections', (tester) async {
    await tester.pumpWidget(ProviderScope(
      // The server decides the copy now; this is its answer for a user with
      // no loans.
      overrides: mockRepositoryOverrides(
        recommendations: MockRecommendationRepository(MockBookRepository(), hasLoanHistory: false),
      ),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const RecommendationsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text("You haven't borrowed anything yet — here's what's popular right now."), findsOneWidget);
    expect(find.text('Trending in the library'), findsOneWidget);
  });

  testWidgets('a user with loans sees the based-on-your-loans copy', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const RecommendationsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Based on your last few loans.'), findsOneWidget);
    expect(find.text('Because you borrowed Introduction to Algorithms'), findsOneWidget);
  });

  group('the restyled recommendations', () {
    testWidgets('recommendations lay covers out in 2 columns at 360 px and 4 at 1200 px', (tester) async {
      _size(tester, 360, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(_columnsInFirstRow(tester), 2);
      // The fixture has only four books a section, so counting covers cannot tell 4
      // columns from 5 or 6: read what the grids were told.
      expect(_crossAxisCounts(tester), [2, 2]);

      _size(tester, 1200, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(_columnsInFirstRow(tester), 4);
      expect(_crossAxisCounts(tester), [4, 4]);
    });

    testWidgets('the column count steps from 2 to 3 at 600 dp and to 4 at 840 dp', (tester) async {
      for (final (width, columns) in [(599.0, 2), (600.0, 3), (839.0, 3), (840.0, 4)]) {
        _size(tester, width, 900);
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        expect(_columnsInFirstRow(tester), columns, reason: '$width px');
        expect(_crossAxisCounts(tester), [columns, columns], reason: '$width px');
      }
    });

    testWidgets('each section is a SectionHeader and its caption over a shrink-wrapped, fixed-aspect grid', (tester) async {
      _size(tester, 360, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.byType(SectionHeader), findsNWidgets(2));
      expect(find.byType(GridView), findsNWidgets(2));
      for (final title in ['Trending in the library', 'Popular in Computer Science']) {
        expect(find.descendant(of: find.byType(SectionHeader), matching: find.text(title)), findsOneWidget);
      }
      expect(find.text('Most borrowed this month'), findsOneWidget);
      expect(find.text('Trending with CSE students'), findsOneWidget);

      for (final grid in tester.widgetList<GridView>(find.byType(GridView))) {
        expect(grid.shrinkWrap, isTrue);
        expect(grid.physics, isA<NeverScrollableScrollPhysics>());
        final delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.childAspectRatio, 0.62);
      }
      // A tile is 0.62 wide for every 1 high.
      final tile = tester.getSize(find.byType(Pressable).first);
      expect(tile.width / tile.height, closeTo(0.62, 0.005));
    });

    testWidgets('a caption sits with its title: 4 dp under it, 12 dp above the grid', (tester) async {
      _size(tester, 360, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      final title = tester.getRect(find.text('Trending in the library'));
      final caption = tester.getRect(find.text('Most borrowed this month'));
      final grid = tester.getRect(find.byType(GridView).first);
      expect(caption.top - title.bottom, Space.s4);
      expect(grid.top - caption.bottom, Space.s12);
    });

    testWidgets('at 1200 px the page is a centred column of at most 720 dp', (tester) async {
      _size(tester, 1200, 900);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.byType(ContentWidth), findsOneWidget);
      final grid = find.byType(GridView).first;
      expect(tester.getSize(grid).width, lessThanOrEqualTo(720));
      expect(tester.getCenter(grid).dx, 600);
    });

    testWidgets('a cover opens its book through a Pressable', (tester) async {
      _size(tester, 360, 900);
      await tester.pumpWidget(_app(router: _router()));
      await tester.pumpAndSettle();

      // One Pressable per cover, and no bare tap area left.
      expect(find.byType(Pressable), findsNWidgets(find.byType(BookCover).evaluate().length));
      // 'b12' is the first book of the first section.
      await tester.tap(find.byType(Pressable).first);
      await tester.pumpAndSettle();
      expect(find.text('book:b12'), findsOneWidget);
    });

    testWidgets('titles and covers survive 2.0 text at 320 px and 360 px', (tester) async {
      for (final width in [320.0, 360.0]) {
        _size(tester, width, 900);
        await tester.pumpWidget(_app(textScale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$width px');
        // A cover is never squeezed away by its title.
        for (final cover in tester.widgetList<BookCover>(find.byType(BookCover))) {
          expect(cover.height, greaterThan(40), reason: '$width px');
        }
      }
    });

    testWidgets('a dark 320 px page with 2.0 text lays out without an exception', (tester) async {
      _size(tester, 320, 900);
      await tester.pumpWidget(_app(textScale: 2, brightness: Brightness.dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// The fresh user's answer: four books in each of two sections.
Widget _app({GoRouter? router, double textScale = 1, Brightness brightness = Brightness.light}) {
  Widget scale(BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      );
  final overrides = mockRepositoryOverrides(
    recommendations: MockRecommendationRepository(MockBookRepository(), hasLoanHistory: false),
  );
  return ProviderScope(
    overrides: overrides,
    child: router == null
        ? MaterialApp(theme: buildSmartLibTheme(brightness), builder: scale, home: const RecommendationsScreen())
        : MaterialApp.router(theme: buildSmartLibTheme(brightness), builder: scale, routerConfig: router),
  );
}

/// Recommendations at `/` and a marker page for a book.
GoRouter _router() => GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const RecommendationsScreen()),
      GoRoute(
        path: '/book/:id',
        builder: (_, state) => Scaffold(body: Text('book:${state.pathParameters['id']}')),
      ),
    ]);

/// How many covers sit on the first row: those at the same height as the first.
int _columnsInFirstRow(WidgetTester tester) {
  final covers = find.byType(BookCover);
  final top = tester.getTopLeft(covers.first).dy;
  return [
    for (var i = 0; i < covers.evaluate().length; i++)
      if (tester.getTopLeft(covers.at(i)).dy == top) i,
  ].length;
}

/// The `crossAxisCount` each section's grid was built with.
List<int> _crossAxisCounts(WidgetTester tester) => [
      for (final grid in tester.widgetList<GridView>(find.byType(GridView)))
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount,
    ];

/// Sets the window to [width] x [height] logical pixels for this test.
void _size(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
