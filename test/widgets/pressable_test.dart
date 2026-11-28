import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/dimens.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/widgets/pressable.dart';

void main() {
  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
        theme: buildSmartLibTheme(),
        builder: (context, home) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion), child: home!),
        home: Scaffold(body: Center(child: child)),
      );

  const tile = SizedBox(width: 200, height: 80, child: Center(child: Text('Dune')));

  double scale(WidgetTester tester) => tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

  testWidgets('Pressable is a button for screen readers, scales to 0.98 while pressed and calls onTap once', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(app(Pressable(onTap: () => taps++, child: tile)));

    // A button for screen readers, named by its content.
    expect(
      tester.getSemantics(find.byType(Pressable)),
      matchesSemantics(
        label: 'Dune',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );

    // Resting at full size.
    expect(scale(tester), 1.0);

    // Held down: it settles at 0.98 after Motion.short.
    final gesture = await tester.startGesture(tester.getCenter(find.byType(Pressable)));
    await tester.pump(kPressTimeout);
    await tester.pump(Motion.short);
    expect(scale(tester), 0.98);
    expect(taps, 0, reason: 'a press is not a tap until the finger lifts');

    // Lifted: the tap lands once and the surface springs back.
    await gesture.up();
    await tester.pump();
    expect(taps, 1);
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('a press that is cancelled by a drag away springs back without a tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(Pressable(onTap: () => taps++, child: tile)));

    final gesture = await tester.startGesture(tester.getCenter(find.byType(Pressable)));
    await tester.pump(kPressTimeout);
    await tester.pump(Motion.short);
    expect(scale(tester), 0.98);

    await gesture.moveBy(const Offset(0, 300));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(scale(tester), 1.0);
    expect(taps, 0);
  });

  testWidgets('semanticLabel, when given, labels the button in place of its content', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(app(Pressable(
      onTap: () => taps++,
      semanticLabel: 'Profile',
      child: const SizedBox(width: 40, height: 40, child: Center(child: Text('RG'))),
    )));

    final node = tester.getSemantics(find.byType(Pressable));
    expect(
      node,
      matchesSemantics(
        label: 'Profile',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    expect(find.bySemanticsLabel('RG'), findsNothing, reason: 'the visible initials are replaced by the label');

    // Screen readers activate it through the semantics tap action.
    tester.semantics.tap(find.semantics.byLabel('Profile'));
    await tester.pump();
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('a null onTap is a disabled button: no scale, no tap', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(const Pressable(onTap: null, child: tile)));

    expect(
      tester.getSemantics(find.byType(Pressable)),
      isSemantics(label: 'Dune', isButton: true, hasEnabledState: true, isEnabled: false, hasTapAction: false),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.byType(Pressable)));
    await tester.pump(kPressTimeout);
    await tester.pump(Motion.short);
    expect(scale(tester), 1.0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
    semantics.dispose();
  });

  testWidgets('the keyboard reaches it: focus, then Enter or Space calls onTap once each', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(Pressable(onTap: () => taps++, child: tile)));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = tester.binding.focusManager.primaryFocus;
    expect(focused?.context?.findAncestorWidgetOfExactType<Pressable>(), isNotNull, reason: 'Tab lands on the Pressable');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(taps, 2);
  });

  group('the keyboard focus ring', () {
    /// The decoration Pressable paints over its surface, or null when there is none.
    BoxDecoration? overlay(WidgetTester tester) {
      final boxes = find.descendant(
        of: find.byType(Pressable),
        matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.position == DecorationPosition.foreground),
      );
      if (boxes.evaluate().isEmpty) return null;
      return tester.widget<DecoratedBox>(boxes.first).decoration as BoxDecoration;
    }

    Color primary(WidgetTester tester) => Theme.of(tester.element(find.byType(Pressable))).colorScheme.primary;
    bool pressableFocused(WidgetTester tester) =>
        tester.binding.focusManager.primaryFocus?.context?.findAncestorWidgetOfExactType<Pressable>() != null;

    testWidgets('Tab shows a 2 dp primary ring with the surface radius; unfocused shows none', (tester) async {
      await tester.pumpWidget(app(Pressable(onTap: () {}, borderRadius: BorderRadius.circular(Radii.md), child: tile)));
      expect(overlay(tester)?.border, isNull, reason: 'unfocused: no ring');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(pressableFocused(tester), true);
      expect(tester.binding.focusManager.highlightMode, FocusHighlightMode.traditional);
      expect(overlay(tester)?.border, Border.all(color: primary(tester), width: 2));
      expect(overlay(tester)?.borderRadius, BorderRadius.circular(Radii.md));
      // Drawn over the face, the size of the face: it adds nothing to the layout.
      expect(tester.getSize(find.byType(Pressable)), const Size(200, 80));

      // Focus moves on: the ring goes.
      tester.binding.focusManager.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(pressableFocused(tester), false);
      expect(overlay(tester)?.border, isNull, reason: 'unfocused again: no ring');
    });

    testWidgets('the ring takes the default card radius of 16', (tester) async {
      await tester.pumpWidget(app(Pressable(onTap: () {}, child: tile)));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(overlay(tester)?.borderRadius, BorderRadius.circular(Radii.lg));
    });

    testWidgets('a touch shows no ring, and takes it away from a focused Pressable', (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(Pressable(onTap: () => taps++, child: tile)));

      await tester.tap(find.byType(Pressable));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(overlay(tester)?.border, isNull, reason: 'a tap draws no ring');

      // Focused from the keyboard, then touched: still focused, but a touch user sees no ring.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(overlay(tester)?.border, isNotNull);
      await tester.tap(find.byType(Pressable));
      await tester.pumpAndSettle();
      expect(taps, 2);
      expect(pressableFocused(tester), true);
      expect(tester.binding.focusManager.highlightMode, FocusHighlightMode.touch);
      expect(overlay(tester)?.border, isNull, reason: 'touch mode: no ring');
    });
  });

  testWidgets('the ripple is clipped to the border radius, 16 by default', (tester) async {
    await tester.pumpWidget(app(Pressable(onTap: () {}, child: tile)));
    expect(tester.widget<InkWell>(find.byType(InkWell)).borderRadius, BorderRadius.circular(Radii.lg));

    await tester.pumpWidget(app(Pressable(onTap: () {}, borderRadius: BorderRadius.circular(Radii.md), child: tile)));
    expect(tester.widget<InkWell>(find.byType(InkWell)).borderRadius, BorderRadius.circular(Radii.md));
  });

  testWidgets('the ripple paints over the child, so an opaque surface does not hide it', (tester) async {
    await tester.pumpWidget(app(Pressable(
      onTap: () {},
      child: Container(width: 200, height: 80, color: Colors.white, child: const Text('Dune')),
    )));

    // The Stack paints its children in order: the surface first, the ink after it.
    final ink = find.descendant(of: find.byType(Pressable), matching: find.byType(InkWell));
    final stack = find.descendant(of: find.byType(Pressable), matching: find.byType(Stack)).first;
    final children = tester.widget<Stack>(stack).children;
    expect(children, hasLength(2));
    expect(find.descendant(of: find.byWidget(children.first), matching: find.byType(Container)), findsOneWidget);
    expect(find.descendant(of: find.byWidget(children.first), matching: find.byType(InkWell)), findsNothing);
    expect(find.descendant(of: find.byWidget(children.last), matching: ink), findsOneWidget);
    // The ink is sized to the surface, not stretched by the Stack.
    expect(tester.getSize(ink), const Size(200, 80));
    expect(tester.getSize(find.byType(Pressable)), const Size(200, 80));
  });

  testWidgets('hovering a Pressable with a mouse keeps its content visible', (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final surface = GlobalKey();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(
        theme: buildSmartLibTheme(brightness),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: surface,
              child: Pressable(
                onTap: () {},
                child: Container(width: 200, height: 80, color: const Color(0xFFFF0000)),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // A pixel of the tile, away from the centre, as the user sees it.
      Future<Color> pixel() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(surface));
        final color = await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = (await image.toByteData())!;
          const x = 20, y = 20;
          final i = (y * image.width + x) * 4;
          return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
        });
        return color!;
      }

      expect(await pixel(), const Color(0xFFFF0000), reason: '$brightness at rest');

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(Pressable)));
      await tester.pumpAndSettle();

      // The hover layer is a tint over the red, not a replacement for it: the
      // pixel is still red-dominant, and is not the theme's opaque surface colour.
      final hovered = await pixel();
      final scheme = buildSmartLibTheme(brightness).colorScheme;
      expect(hovered, isNot(const Color(0xFFFF0000)), reason: '$brightness: the hover layer is drawn');
      expect(hovered, isNot(scheme.surfaceContainerHigh), reason: '$brightness hovered');
      expect(hovered.r, greaterThan(0.8), reason: '$brightness hovered pixel is still red: $hovered');
      expect(hovered.g, lessThan(0.2), reason: '$brightness hovered pixel is still red: $hovered');
      expect(hovered.b, lessThan(0.2), reason: '$brightness hovered pixel is still red: $hovered');

      // Off the mouse, so the next theme starts from rest.
      await mouse.removePointer();
    }
  });

  testWidgets('it takes the width it is given, like any child', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Row(children: [
          Expanded(child: Pressable(onTap: () {}, child: const SizedBox(height: 50, child: Text('a')))),
          Expanded(child: Pressable(onTap: () {}, child: const SizedBox(height: 50, child: Text('b')))),
        ]),
      ),
    ));
    expect(tester.getSize(find.byType(Pressable).first).width, 400);
    expect(tester.getSize(find.byType(Pressable).last).width, 400);
  });

  testWidgets('the scale takes Motion.short, and is instant under reduce motion', (tester) async {
    await tester.pumpWidget(app(Pressable(onTap: () {}, child: tile)));
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration, Motion.short);

    await tester.pumpWidget(app(Pressable(onTap: () {}, child: tile), reduceMotion: true));
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration, Duration.zero);
  });

  testWidgets('it settles, so pumpAndSettle returns while it is held and after', (tester) async {
    await tester.pumpWidget(app(Pressable(onTap: () {}, child: tile)));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(Pressable)));
    await tester.pumpAndSettle();
    expect(scale(tester), 0.98);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
  });
}
