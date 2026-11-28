import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/catalog/search_screen.dart';
import 'package:smartlib_frontend/widgets/book_cover.dart';
import 'package:smartlib_frontend/widgets/kit.dart';
import 'package:smartlib_frontend/widgets/pressable.dart';
import '../../support/mock_overrides.dart';

/// Search at `/` and a marker page for a book, so a tap on a result can be seen
/// arriving at its route.
GoRouter _router() => GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const SearchScreen()),
        GoRoute(
          path: '/book/:id',
          builder: (_, state) => Scaffold(body: Text('book:${state.pathParameters['id']}')),
        ),
      ],
    );

Widget _routedSearch(GoRouter router, {double textScale = 1}) => ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp.router(
        theme: buildSmartLibTheme(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );

void main() {
  testWidgets('shows all 12 seeded books by default', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const SearchScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('12 results'), findsOneWidget);
  });

  testWidgets('typing a query with no matches shows the empty state',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(
        theme: buildSmartLibTheme(),
        home: const SearchScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nonexistent book title');
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);
    expect(find.text('Clear search'), findsOneWidget);
  });

  testWidgets('Clear search empties the field and brings every book back', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const SearchScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nonexistent book title');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('12 results'), findsOneWidget);
    // The field no longer holds the old text: its hint shows again.
    expect(find.text('nonexistent book title'), findsNothing);
    expect(find.text('Title or author'), findsOneWidget);
  });

  testWidgets('the field still shows the query the results are filtered by after leaving Search and coming back', (tester) async {
    // Tabs are a plain ShellRoute, so going to another tab disposes Search and a
    // return builds it fresh, while the query itself lives on in its provider.
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const SearchScreen()),
      GoRoute(path: '/other', builder: (_, __) => const Scaffold(body: Text('other'))),
    ]);
    await tester.pumpWidget(_routedSearch(router));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nonexistent book title');
    await tester.pumpAndSettle();

    router.go('/other');
    await tester.pumpAndSettle();
    router.go('/');
    await tester.pumpAndSettle();

    expect(find.text('No results'), findsOneWidget);
    expect(find.text('nonexistent book title'), findsOneWidget,
        reason: 'the field shows the query that is filtering the list');
  });

  testWidgets('choosing a genre chip sends a selection click, and still filters by it', (tester) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add((call.arguments as String).replaceFirst('HapticFeedbackType.', ''));
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(
      overrides: mockRepositoryOverrides(),
      child: MaterialApp(theme: buildSmartLibTheme(), home: const SearchScreen()),
    ));
    await tester.pumpAndSettle();
    haptics.clear();

    final chip = find.widgetWithText(ChoiceChip, 'Algorithms');
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(haptics, ['selectionClick']);
    expect(tester.widget<ChoiceChip>(chip).selected, true, reason: 'the chip is still chosen');
    expect(find.text('12 results'), findsNothing, reason: 'and the list is filtered');
  });

  testWidgets('search results are Cards that still open the book', (tester) async {
    final router = _router();
    await tester.pumpWidget(_routedSearch(router));
    await tester.pumpAndSettle();

    // The first result: a Card holding a 48 x 64 cover, the title, the author and
    // today's availability text (b1 has one free copy).
    final card = find.ancestor(of: find.text('Introduction to Algorithms'), matching: find.byType(Card));
    expect(card, findsOneWidget);
    final cover = find.descendant(of: card, matching: find.byType(BookCover));
    expect(tester.getSize(cover), const Size(48, 64));
    expect(find.descendant(of: card, matching: find.text('Cormen, Leiserson, Rivest & Stein')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('1 available')), findsOneWidget);

    // The title is titleMedium, the author and the availability line bodySmall.
    final text = Theme.of(tester.element(card)).textTheme;
    expect(tester.widget<Text>(find.text('Introduction to Algorithms')).style, text.titleMedium);
    expect(tester.widget<Text>(find.text('Cormen, Leiserson, Rivest & Stein')).style, text.bodySmall);
    // "1 available" is more than one word, so it is a line, not a badge.
    expect(tester.widget<Text>(find.descendant(of: card, matching: find.text('1 available'))).style, text.bodySmall);
    expect(find.byType(StatusBadge), findsNothing);

    // One Pressable fills the Card (inside it, so it shares the Card's semantics
    // boundary), and the results fade in together.
    final pressable = find.descendant(of: card, matching: find.byType(Pressable));
    expect(pressable, findsOneWidget);
    expect(find.ancestor(of: card, matching: find.byType(FadeInOnce)), findsOneWidget);

    // A Pressable's ink sits over its face, so the tap goes to the Pressable.
    await tester.tap(pressable);
    await tester.pumpAndSettle();
    expect(find.text('book:b1'), findsOneWidget);
  });

  testWidgets('each search result is one screen-reader button carrying its title, author and availability', (tester) async {
    // Disposed in `finally`, not in addTearDown: the binding checks for a live handle
    // before the teardowns run.
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_routedSearch(_router()));
      await tester.pumpAndSettle();

      // The first result is b1, with one free copy. Its Pressable is the one node a
      // reader meets: a tappable button that says all three lines, as the ListTile did,
      // not an unnamed button beside a separate text node.
      final node = tester.getSemantics(find.byType(Pressable).first);
      expect(node, isSemantics(isButton: true, hasTapAction: true));
      expect(node.label, contains('Introduction to Algorithms'));
      expect(node.label, contains('Cormen, Leiserson, Rivest & Stein'));
      expect(node.label, contains('1 available'));
    } finally {
      handle.dispose();
    }
  });

  testWidgets('the search field is the themed filled field with a search icon', (tester) async {
    await tester.pumpWidget(_routedSearch(_router()));
    await tester.pumpAndSettle();

    final field = find.byType(TextField);
    expect(find.descendant(of: field, matching: find.byIcon(Icons.search)), findsOneWidget);
    expect(find.text('Title or author'), findsOneWidget);
    // The fill and the radius-12 border come from the theme, not from the screen.
    expect(tester.widget<TextField>(field).decoration!.filled, isNull);
    final decorator = tester.widget<InputDecorator>(find.descendant(of: field, matching: find.byType(InputDecorator)));
    expect(decorator.decoration.filled, isTrue);
    expect((decorator.decoration.border! as OutlineInputBorder).borderRadius, BorderRadius.circular(12));
  });

  testWidgets('Search at 320 px wide with 2.0 text renders without overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_routedSearch(_router(), textScale: 2));
    await tester.pumpAndSettle();

    expect(find.text('Introduction to Algorithms'), findsOneWidget);
    expect(find.text('12 results'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
