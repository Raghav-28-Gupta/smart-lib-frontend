import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/motion.dart';
import 'package:smartlib_frontend/widgets/growing_body.dart';

/// A body that is [height] tall, under the reduce-motion setting the test asks for.
Widget _app({required double height, bool disableAnimations = false}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: GrowingBody(child: SizedBox(width: 100, height: height)),
        ),
      ),
    );

void main() {
  testWidgets('it is an AnimatedSize of the medium duration, and growing the body animates it', (tester) async {
    await tester.pumpWidget(_app(height: 40));
    final animated = find.descendant(of: find.byType(GrowingBody), matching: find.byType(AnimatedSize));
    expect(animated, findsOneWidget);
    expect(tester.widget<AnimatedSize>(animated).duration, Motion.medium);
    expect(tester.widget<AnimatedSize>(animated).curve, Motion.enter);
    expect(tester.widget<AnimatedSize>(animated).alignment, Alignment.topCenter);

    await tester.pumpWidget(_app(height: 120));
    await tester.pump(Motion.medium ~/ 2);
    final halfway = tester.getSize(find.byType(GrowingBody)).height;
    expect(halfway, greaterThan(40));
    expect(halfway, lessThan(120));

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(GrowingBody)).height, 120);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with reduced motion the body changes size at once, with no AnimatedSize (which asserts with a zero duration)', (tester) async {
    await tester.pumpWidget(_app(height: 40, disableAnimations: true));
    expect(find.byType(AnimatedSize), findsNothing);

    await tester.pumpWidget(_app(height: 120, disableAnimations: true));
    expect(tester.getSize(find.byType(GrowingBody)).height, 120);
    expect(tester.takeException(), isNull);
  });
}
