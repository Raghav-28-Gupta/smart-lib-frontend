import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/dimens.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/core/theme/smartlib_tokens.dart';
import 'package:smartlib_frontend/core/ui/breakpoints.dart';
import 'package:smartlib_frontend/widgets/empty_state.dart';
import 'package:smartlib_frontend/widgets/error_state.dart';
import 'package:smartlib_frontend/widgets/kit.dart';

void main() {
  /// Sizes the test window to [width] x [height] logical pixels (one device pixel
  /// per logical one), restored when the test ends.
  void useWindow(WidgetTester tester, double width, [double height = 800]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.reset);
  }

  // Keyed by brightness: a MaterialApp given a new theme animates to it, so a
  // test that loops over both brightnesses would read the previous one's colours.
  Widget app(Widget child, {Brightness brightness = Brightness.light}) => MaterialApp(
        key: ValueKey(brightness),
        theme: buildSmartLibTheme(brightness),
        home: Scaffold(body: child),
      );

  /// The one [DecoratedBox] under [of], as its [BoxDecoration].
  BoxDecoration decorationOf(WidgetTester tester, Finder of) =>
      tester.widget<DecoratedBox>(find.descendant(of: of, matching: find.byType(DecoratedBox))).decoration as BoxDecoration;

  testWidgets('SectionHeader shows the title and its action is a TextButton that calls onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(SectionHeader(title: 'Fines', actionLabel: 'See all', onAction: () => taps++)));

    expect(find.text('Fines'), findsOneWidget);
    final titleStyle = tester.widget<Text>(find.text('Fines')).style;
    expect(titleStyle, Theme.of(tester.element(find.text('Fines'))).textTheme.titleSmall);

    final action = find.widgetWithText(TextButton, 'See all');
    expect(action, findsOneWidget);
    await tester.tap(action);
    expect(taps, 1);
  });

  testWidgets('SectionHeader without an action has no button and shows leading and trailing', (tester) async {
    await tester.pumpWidget(app(const Align(
      alignment: Alignment.topLeft,
      child: SectionHeader(
        title: 'Fines',
        leading: Icon(Icons.receipt_long_outlined, key: Key('leading')),
        trailing: Text('Outstanding: ₹30'),
      ),
    )));

    expect(find.byType(TextButton), findsNothing);
    expect(find.byKey(const Key('leading')), findsOneWidget);
    expect(find.text('Outstanding: ₹30'), findsOneWidget);
    // In order along the row: leading, title, trailing.
    expect(tester.getTopLeft(find.byKey(const Key('leading'))).dx, lessThan(tester.getTopLeft(find.text('Fines')).dx));
    expect(tester.getTopLeft(find.text('Fines')).dx, lessThan(tester.getTopLeft(find.text('Outstanding: ₹30')).dx));
  });

  testWidgets('SectionHeader leaves 12 dp below its title', (tester) async {
    await tester.pumpWidget(app(const Align(alignment: Alignment.topLeft, child: SectionHeader(title: 'Fines'))));

    final header = tester.getBottomLeft(find.byType(SectionHeader)).dy;
    final title = tester.getBottomLeft(find.text('Fines')).dy;
    expect(header - title, Space.s12);
  });

  testWidgets('SectionHeader keeps the title, trailing and action on one line at normal text size', (tester) async {
    // 600 dp: the test font (Ahem) draws every glyph as wide as it is tall, far
    // wider than Inter, so a phone width would not fit this text on one line here.
    useWindow(tester, 600);
    await tester.pumpWidget(app(const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SectionHeader(title: 'Fines', trailing: Text('Outstanding: ₹30'), actionLabel: 'See all'),
    )));

    final title = tester.getRect(find.text('Fines'));
    final trailing = tester.getRect(find.text('Outstanding: ₹30'));
    final action = tester.getRect(find.widgetWithText(TextButton, 'See all'));
    expect((title.center.dy - action.center.dy).abs(), lessThan(1));
    expect((trailing.center.dy - action.center.dy).abs(), lessThan(1));
    expect(title.left, 16, reason: 'the title starts at the left edge');
    expect(action.right, 600 - 16, reason: 'the action ends at the right edge');
    expect(trailing.right, lessThan(action.left), reason: 'trailing sits before the action');
  });

  testWidgets('SectionHeader never lets its title touch the action: 8 dp apart, or the action drops a line', (tester) async {
    // Measure the two parts with room to spare, then give the header 4 dp less than
    // they need with an 8 dp gap.
    Widget header(double width) => app(Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: SectionHeader(title: 'Fines', actionLabel: 'See all', onAction: () {})),
        ));
    await tester.pumpWidget(header(600));
    final titleWidth = tester.getSize(find.text('Fines')).width;
    final actionWidth = tester.getSize(find.byType(TextButton)).width;

    await tester.pumpWidget(header(titleWidth + actionWidth + 4));
    final title = tester.getRect(find.text('Fines'));
    final action = tester.getRect(find.byType(TextButton));
    final sameLine = action.top < title.bottom;
    if (sameLine) {
      expect(action.left - title.right, greaterThanOrEqualTo(Space.s8));
    } else {
      expect(action.left, title.left, reason: 'a dropped action starts the next line');
    }
    expect(sameLine, isFalse, reason: '4 dp is less than the 8 dp gap, so the action drops');
  });

  testWidgets('SectionHeader with a trailing and an action does not overflow at 320 dp and 2.0 text', (tester) async {
    useWindow(tester, 320);
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(),
      builder: (context, home) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: home!),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(
            title: 'Fines',
            trailing: const Text('Outstanding: ₹30'),
            actionLabel: 'See all',
            onAction: () => taps++,
          ),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.text('Fines'), findsOneWidget);
    expect(find.text('Outstanding: ₹30'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'See all'), findsOneWidget);

    // Everything stays inside the 320 dp window, and the action still works.
    for (final text in ['Fines', 'Outstanding: ₹30', 'See all']) {
      final rect = tester.getRect(find.text(text));
      expect(rect.left, greaterThanOrEqualTo(0), reason: text);
      expect(rect.right, lessThanOrEqualTo(320), reason: text);
    }
    await tester.tap(find.widgetWithText(TextButton, 'See all'));
    expect(taps, 1);
  });

  testWidgets('SectionHeader marks its title as a heading for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(const SectionHeader(title: 'Fines')));

    expect(
      tester.getSemantics(find.text('Fines')),
      matchesSemantics(label: 'Fines', isHeader: true),
    );
    semantics.dispose();
  });

  testWidgets('StatusBadge shows its label exactly and takes its tone colours in light and dark', (tester) async {
    for (final brightness in Brightness.values) {
      final scheme = buildSmartLibTheme(brightness).colorScheme;
      final tokens = brightness == Brightness.dark ? SmartLibTokens.dark : SmartLibTokens.light;
      final expected = <BadgeTone, ({Color fill, Color text})>{
        BadgeTone.neutral: (fill: scheme.surfaceContainer, text: scheme.onSurfaceVariant),
        BadgeTone.accent: (fill: scheme.primaryContainer, text: scheme.onPrimaryContainer),
        BadgeTone.success: (fill: tokens.successContainer, text: tokens.success),
        BadgeTone.warning: (fill: tokens.warningContainer, text: tokens.warning),
        BadgeTone.error: (fill: scheme.errorContainer, text: scheme.onErrorContainer),
      };

      for (final tone in BadgeTone.values) {
        // A mixed-case label that no transform could return unchanged.
        final label = 'Outstanding ${tone.name}';
        await tester.pumpWidget(app(
          Align(alignment: Alignment.topLeft, child: StatusBadge(label: label, tone: tone)),
          brightness: brightness,
        ));

        final reason = '${brightness.name} ${tone.name}';
        expect(find.text(label), findsOneWidget, reason: reason);
        expect(tester.widget<Text>(find.text(label)).data, label, reason: reason);

        final decoration = decorationOf(tester, find.byType(StatusBadge));
        expect(decoration.color, expected[tone]!.fill, reason: reason);
        expect(decoration.borderRadius, BorderRadius.circular(Radii.sm), reason: reason);
        expect(tester.widget<Text>(find.text(label)).style!.color, expected[tone]!.text, reason: reason);
      }
    }
  });

  testWidgets('StatusBadge is 24 dp high with 8 dp either side of a labelMedium label', (tester) async {
    await tester.pumpWidget(app(const Align(
      alignment: Alignment.topLeft,
      child: StatusBadge(label: 'Outstanding', tone: BadgeTone.error),
    )));

    final badge = tester.getRect(find.byType(StatusBadge));
    final label = tester.getRect(find.text('Outstanding'));
    expect(badge.height, 24);
    expect(label.left - badge.left, Space.s8);
    expect(badge.right - label.right, Space.s8);
    final style = tester.widget<Text>(find.text('Outstanding')).style!;
    expect(style.fontSize, Theme.of(tester.element(find.text('Outstanding'))).textTheme.labelMedium!.fontSize);
  });

  testWidgets('StatusBadge grows with the text size instead of clipping its label', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(),
      builder: (context, home) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: home!),
      home: const Scaffold(
        body: Align(alignment: Alignment.topLeft, child: StatusBadge(label: 'Outstanding', tone: BadgeTone.error)),
      ),
    ));

    final badge = tester.getRect(find.byType(StatusBadge));
    final label = tester.getRect(find.text('Outstanding'));
    expect(badge.height, greaterThanOrEqualTo(24));
    expect(label.height, lessThanOrEqualTo(badge.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('IconTile is a 40 dp primaryContainer square of radius 12 with a 20 dp onPrimaryContainer icon', (tester) async {
    await tester.pumpWidget(app(const Align(alignment: Alignment.topLeft, child: IconTile(icon: Icons.event_seat_outlined))));
    final scheme = buildSmartLibTheme().colorScheme;

    expect(tester.getSize(find.byType(IconTile)), const Size(40, 40));
    final decoration = decorationOf(tester, find.byType(IconTile));
    expect(decoration.color, scheme.primaryContainer);
    expect(decoration.borderRadius, BorderRadius.circular(Radii.md));
    final icon = tester.widget<Icon>(find.byIcon(Icons.event_seat_outlined));
    expect(icon.size, 20);
    expect(icon.color, scheme.onPrimaryContainer);

    await tester.pumpWidget(app(const Align(alignment: Alignment.topLeft, child: IconTile(icon: Icons.event_seat_outlined, size: 56))));
    expect(tester.getSize(find.byType(IconTile)), const Size(56, 56));
  });

  testWidgets('ContentWidth caps at 720 at 1200 px and is full width at 800 px', (tester) async {
    const child = SizedBox.expand(key: Key('content'));

    useWindow(tester, 1200);
    await tester.pumpWidget(app(const ContentWidth(child: child)));
    final wide = tester.getRect(find.byKey(const Key('content')));
    expect(wide.width, 720);
    expect(wide.left, (1200 - 720) / 2, reason: 'the column is centred');

    useWindow(tester, 800);
    await tester.pumpWidget(app(const ContentWidth(child: child)));
    expect(tester.getSize(find.byKey(const Key('content'))).width, 800);

    // The cap applies from the breakpoint, and maxWidth overrides it.
    useWindow(tester, 839);
    await tester.pumpWidget(app(const ContentWidth(child: child)));
    expect(tester.getSize(find.byKey(const Key('content'))).width, 839);
    useWindow(tester, 840);
    await tester.pumpWidget(app(const ContentWidth(child: child)));
    expect(tester.getSize(find.byKey(const Key('content'))).width, 720);
    await tester.pumpWidget(app(const ContentWidth(maxWidth: 600, child: child)));
    expect(tester.getSize(find.byKey(const Key('content'))).width, 600);
  });

  testWidgets("ContentWidth keeps its child's state when the window crosses 840 dp", (tester) async {
    _ProbeState.created = 0;
    _ProbeState.disposed = 0;

    useWindow(tester, 800);
    await tester.pumpWidget(app(const ContentWidth(child: _Probe())));
    await tester.enterText(find.byType(TextField), 'typed before the resize');
    final state = tester.state<_ProbeState>(find.byType(_Probe));

    // Out to a wide window and back, resizing the one mounted tree (no new pumpWidget).
    for (final width in [1200.0, 800.0, 840.0, 839.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pump();
      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(state), reason: 'at $width px');
      expect(find.text('typed before the resize'), findsOneWidget, reason: 'at $width px');
    }
    expect((_ProbeState.created, _ProbeState.disposed), (1, 0));

    // And the cap did follow the resize.
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pump();
    expect(tester.getSize(find.byType(_Probe)).width, 720);
  });

  testWidgets('ContentWidth: a Scaffold child fills the height and a short child sits at the top', (tester) async {
    useWindow(tester, 1200);

    await tester.pumpWidget(app(const ContentWidth(child: Scaffold(key: Key('inner')))));
    expect(tester.getSize(find.byKey(const Key('inner'))), const Size(720, 800));
    expect(tester.getTopLeft(find.byKey(const Key('inner'))), const Offset(240, 0));

    await tester.pumpWidget(app(ContentWidth(child: ListView(key: const Key('list'), children: const [Text('one')]))));
    expect(tester.getSize(find.byKey(const Key('list'))), const Size(720, 800));

    await tester.pumpWidget(app(const ContentWidth(child: SizedBox(key: Key('short'), height: 50))));
    expect(tester.getSize(find.byKey(const Key('short'))), const Size(720, 50));
    expect(tester.getTopLeft(find.byKey(const Key('short'))), const Offset(240, 0));

    // Below the breakpoint the same holds at the full width.
    useWindow(tester, 800);
    await tester.pumpWidget(app(const ContentWidth(child: Scaffold(key: Key('inner')))));
    expect(tester.getSize(find.byKey(const Key('inner'))), const Size(800, 800));
    await tester.pumpWidget(app(const ContentWidth(child: SizedBox(key: Key('short'), height: 50))));
    expect(tester.getRect(find.byKey(const Key('short'))), const Rect.fromLTWH(0, 0, 800, 50));
  });

  testWidgets('pageGutter is 16 at 360 px and 24 at 700 px; isExpandedWidth flips at 840', (tester) async {
    late double gutter;
    late bool expanded;
    Future<void> at(double width) async {
      useWindow(tester, width);
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) {
          gutter = pageGutter(context);
          expanded = isExpandedWidth(context);
          return const SizedBox();
        }),
      ));
    }

    expect(kExpandedWidth, 840);

    await at(360);
    expect((gutter, expanded), (16.0, false));
    await at(599);
    expect((gutter, expanded), (16.0, false));
    await at(600);
    expect((gutter, expanded), (24.0, false));
    await at(700);
    expect((gutter, expanded), (24.0, false));
    await at(839);
    expect((gutter, expanded), (24.0, false));
    await at(840);
    expect((gutter, expanded), (24.0, true));
    await at(1200);
    expect((gutter, expanded), (24.0, true));
  });

  group('the shared states', () {
    /// A 64 dp circle in surfaceContainer holding the icon in onSurfaceVariant at 28.
    void expectIconCircle(WidgetTester tester, Finder state, IconData icon, {Brightness brightness = Brightness.light}) {
      final scheme = buildSmartLibTheme(brightness).colorScheme;
      final circle = find.descendant(
        of: state,
        matching: find.byWidgetPredicate((w) => w is DecoratedBox && (w.decoration as BoxDecoration).shape == BoxShape.circle),
      );
      expect(circle, findsOneWidget);
      expect(tester.getSize(circle), const Size(64, 64));
      expect((tester.widget<DecoratedBox>(circle).decoration as BoxDecoration).color, scheme.surfaceContainer);
      expect(find.descendant(of: circle, matching: find.byIcon(icon)), findsOneWidget);
      final glyph = tester.widget<Icon>(find.descendant(of: circle, matching: find.byIcon(icon)));
      expect(glyph.size, 28);
      expect(glyph.color, scheme.onSurfaceVariant);
    }

    testWidgets('ErrorState keeps its texts and an OutlinedButton Retry inside a tinted icon circle', (tester) async {
      var retried = 0;
      await tester.pumpWidget(app(ErrorState(title: "Couldn't load your loans", onRetry: () => retried++)));

      expect(find.text("Couldn't load your loans"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expectIconCircle(tester, find.byType(ErrorState), Icons.error_outline);

      final retry = find.widgetWithText(OutlinedButton, 'Retry');
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      expect(retried, 1);

      // The body can be replaced, as before.
      await tester.pumpWidget(app(ErrorState(title: 'Oops', body: 'Server is down.', onRetry: () {})));
      expect(find.text('Server is down.'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsNothing);
    });

    testWidgets('EmptyState keeps its texts and an OutlinedButton action inside a tinted icon circle, in light and dark', (tester) async {
      for (final brightness in Brightness.values) {
        var tapped = 0;
        await tester.pumpWidget(app(
          EmptyState(
            icon: Icons.search,
            title: 'No results',
            body: 'Try another search.',
            actionLabel: 'Clear search',
            onAction: () => tapped++,
          ),
          brightness: brightness,
        ));

        expect(find.text('No results'), findsOneWidget);
        expect(find.text('Try another search.'), findsOneWidget);
        expectIconCircle(tester, find.byType(EmptyState), Icons.search, brightness: brightness);

        // Title in titleMedium; body in bodyMedium, muted.
        final theme = Theme.of(tester.element(find.text('No results')));
        expect(tester.widget<Text>(find.text('No results')).style, theme.textTheme.titleMedium);
        final body = tester.widget<Text>(find.text('Try another search.')).style!;
        expect(body.fontSize, theme.textTheme.bodyMedium!.fontSize);
        expect(body.color, theme.colorScheme.onSurfaceVariant);

        await tester.tap(find.widgetWithText(OutlinedButton, 'Clear search'));
        expect(tapped, 1);
      }
    });

    testWidgets('EmptyState without a body or an action shows only the circle and the title', (tester) async {
      await tester.pumpWidget(app(const EmptyState(icon: Icons.inbox_outlined, title: 'Nothing here')));

      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(Text), findsOneWidget);
      expectIconCircle(tester, find.byType(EmptyState), Icons.inbox_outlined);
    });
  });
}

/// A child that holds State (a controller with typed text) and counts its
/// lifecycle, so a test can see whether it was rebuilt from scratch.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  static int created = 0;
  static int disposed = 0;

  final controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    created++;
  }

  @override
  void dispose() {
    disposed++;
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: controller);
}
