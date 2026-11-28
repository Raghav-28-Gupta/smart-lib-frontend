import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';

/// A tree with just enough around [builder] for a page transition: a text
/// direction and a [MediaQuery] that says whether animations are disabled.
Widget _host({required bool reduceMotion, required WidgetBuilder builder}) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Builder(builder: builder),
      ),
    );

void main() {
  const page = SizedBox(key: Key('page'), width: 10, height: 10);

  testWidgets('the page builder returns the child unwrapped when animations are disabled', (tester) async {
    const builder = SmartLibPageTransitionsBuilder();
    final route = MaterialPageRoute<void>(builder: (_) => page);
    addTearDown(route.dispose);
    late Widget result;
    await tester.pumpWidget(_host(
      reduceMotion: true,
      builder: (context) => result = builder.buildTransitions<void>(
        route,
        context,
        const AlwaysStoppedAnimation(0.5),
        const AlwaysStoppedAnimation(0.0),
        page,
      ),
    ));

    expect(identical(result, page), isTrue);
    expect(find.byType(FadeTransition), findsNothing);
    expect(find.byType(SlideTransition), findsNothing);
  });

  testWidgets('the page builder fades and slides when animations are on', (tester) async {
    const builder = SmartLibPageTransitionsBuilder();
    final route = MaterialPageRoute<void>(builder: (_) => page);
    addTearDown(route.dispose);
    final controller = AnimationController(vsync: tester, duration: Motion.long);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(
      reduceMotion: false,
      builder: (context) => builder.buildTransitions<void>(
        route,
        context,
        controller,
        const AlwaysStoppedAnimation(0.0),
        page,
      ),
    ));

    final fade = find.byType(FadeTransition), slide = find.byType(SlideTransition);
    expect(fade, findsOneWidget);
    expect(slide, findsOneWidget);
    expect(find.byKey(const Key('page')), findsOneWidget);

    // Entering: transparent and 4% of the page's height below its place, then home.
    FadeTransition fadeAt(double t) {
      controller.value = t;
      return tester.widget<FadeTransition>(fade);
    }

    SlideTransition slideAt(double t) {
      controller.value = t;
      return tester.widget<SlideTransition>(slide);
    }

    expect(fadeAt(0).opacity.value, 0.0);
    expect(slideAt(0).position.value, const Offset(0, 0.04));
    expect(fadeAt(1).opacity.value, 1.0);
    expect(slideAt(1).position.value, Offset.zero);

    // The enter curve eases out: halfway through the time is more than halfway there.
    final eased = Motion.enter.transform(0.5);
    expect(eased, greaterThan(0.5));
    expect(fadeAt(0.5).opacity.value, closeTo(eased, 1e-9));
    expect(slideAt(0.5).position.value.dy, closeTo(0.04 * (1 - eased), 1e-9));
  });

  testWidgets('the page builder runs backwards on pop: the same fade and slide from the end', (tester) async {
    const builder = SmartLibPageTransitionsBuilder();
    final route = MaterialPageRoute<void>(builder: (_) => page);
    addTearDown(route.dispose);
    final controller = AnimationController(vsync: tester, duration: Motion.long, value: 1);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(
      reduceMotion: false,
      builder: (context) =>
          builder.buildTransitions<void>(route, context, controller, const AlwaysStoppedAnimation(0.0), page),
    ));

    final fade = tester.widget<FadeTransition>(find.byType(FadeTransition));
    final slide = tester.widget<SlideTransition>(find.byType(SlideTransition));
    expect(fade.opacity.value, 1.0);

    // Popping drives the route's animation from 1 to 0, which fades the page out
    // and slides it back down.
    final reverse = controller.reverse();
    await tester.pump();
    await tester.pump(Motion.long ~/ 2);
    expect(fade.opacity.value, lessThan(1.0));
    expect(slide.position.value.dy, greaterThan(0.0));
    await tester.pump(Motion.long);
    await reverse;
    expect(fade.opacity.value, 0.0);
    expect(slide.position.value, const Offset(0, 0.04));
  });

  test('the page builder takes Motion.long both ways', () {
    const builder = SmartLibPageTransitionsBuilder();
    expect(builder.transitionDuration, Motion.long);
    expect(builder.reverseTransitionDuration, Motion.long);
  });

  testWidgets('the theme registers the page builder for every platform, and a pushed route takes Motion.long', (tester) async {
    for (final theme in [buildSmartLibTheme(), buildSmartLibTheme(Brightness.dark)]) {
      final builders = theme.pageTransitionsTheme.builders;
      for (final platform in TargetPlatform.values) {
        expect(builders[platform], isA<SmartLibPageTransitionsBuilder>(), reason: '$platform');
      }
    }

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(),
      navigatorKey: navigator,
      home: const Scaffold(body: Text('first')),
    ));
    final route = MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('second')));
    navigator.currentState!.push(route);
    await tester.pump();
    // The route asks the theme's builder for its durations, in and out.
    expect(route.transitionDuration, Motion.long);
    expect(route.reverseTransitionDuration, Motion.long);

    // Arriving takes 350 ms: not there at 349, there at 350.
    await tester.pump(); // the first frame of the transition
    await tester.pump(Motion.long - const Duration(milliseconds: 1));
    expect(route.animation!.value, lessThan(1.0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(route.animation!.value, 1.0);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);

    // Back reverses it over the same time, and that settles too.
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(Motion.long - const Duration(milliseconds: 1));
    expect(route.animation!.value, greaterThan(0.0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(route.animation!.value, 0.0);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
    expect(find.text('first'), findsOneWidget);
  });

  test('the motion tokens are the spec values', () {
    expect(Motion.short, const Duration(milliseconds: 150));
    expect(Motion.medium, const Duration(milliseconds: 250));
    expect(Motion.long, const Duration(milliseconds: 350));
    expect(Motion.tab, const Duration(milliseconds: 200));
    expect(Motion.enter, Curves.easeOutCubic);
    expect(Motion.exit, Curves.easeInCubic);
  });

  testWidgets('Motion.of is zero under reduce motion and the token otherwise', (tester) async {
    Future<Duration> read(Duration token, {bool? reduceMotion}) async {
      late Duration result;
      Widget probe = Builder(builder: (context) {
        result = Motion.of(context, token);
        return const SizedBox();
      });
      if (reduceMotion != null) probe = MediaQuery(data: MediaQueryData(disableAnimations: reduceMotion), child: probe);
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: probe));
      return result;
    }

    for (final token in [Motion.short, Motion.medium, Motion.long, Motion.tab]) {
      expect(await read(token, reduceMotion: true), Duration.zero, reason: 'reduce motion, $token');
      expect(await read(token, reduceMotion: false), token, reason: 'animations on, $token');
      expect(await read(token), token, reason: 'no MediaQuery, $token');
    }
  });

  group('FadeInOnce', () {
    Widget app({required bool reduceMotion, required Widget child}) => Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(data: MediaQueryData(disableAnimations: reduceMotion), child: child),
        );

    double opacity(WidgetTester tester) => tester
        .widget<FadeTransition>(find.descendant(of: find.byType(FadeInOnce), matching: find.byType(FadeTransition)))
        .opacity
        .value;

    testWidgets('FadeInOnce reaches full opacity after 250 ms and never animates again', (tester) async {
      await tester.pumpWidget(app(reduceMotion: false, child: const FadeInOnce(child: Text('list'))));
      expect(opacity(tester), 0.0);

      await tester.pump(const Duration(milliseconds: 125));
      expect(opacity(tester), allOf(greaterThan(0.0), lessThan(1.0)));
      await tester.pump(const Duration(milliseconds: 124));
      expect(opacity(tester), lessThan(1.0));
      await tester.pump(const Duration(milliseconds: 1));
      expect(opacity(tester), 1.0);
      await tester.pumpAndSettle();
      expect(opacity(tester), 1.0);
      expect(tester.hasRunningAnimations, isFalse);

      // The same state with new content, new text and a changed MediaQuery: it stays
      // at full opacity and nothing animates.
      await tester.pumpWidget(app(reduceMotion: false, child: const FadeInOnce(child: Text('list, reloaded'))));
      expect(find.text('list, reloaded'), findsOneWidget);
      expect(opacity(tester), 1.0);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(app(reduceMotion: true, child: const FadeInOnce(child: Text('list, reloaded'))));
      await tester.pumpWidget(app(reduceMotion: false, child: const FadeInOnce(child: Text('list, reloaded'))));
      expect(opacity(tester), 1.0);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('FadeInOnce is at full opacity at once under reduce motion', (tester) async {
      await tester.pumpWidget(app(reduceMotion: true, child: const FadeInOnce(child: Text('list'))));
      expect(opacity(tester), 1.0);
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('list'), findsOneWidget);
    });

    testWidgets('FadeInOnce settles, so pumpAndSettle returns', (tester) async {
      await tester.pumpWidget(app(reduceMotion: false, child: const FadeInOnce(child: Text('list'))));
      await tester.pumpAndSettle();
      expect(opacity(tester), 1.0);
    });
  });
}
