import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/widgets/reliability_ring.dart';

void main() {
  Future<ReliabilityRingPainter> pumpRing(WidgetTester tester, Brightness brightness) async {
    // A fresh tree each time, so the theme does not animate from the previous one.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(brightness),
      home: const Scaffold(body: Center(child: ReliabilityRing(fraction: 0.8, centerLabel: '80%'))),
    ));
    await tester.pumpAndSettle();
    return tester
        .widgetList<CustomPaint>(find.descendant(of: find.byType(ReliabilityRing), matching: find.byType(CustomPaint)))
        .map((c) => c.painter)
        .whereType<ReliabilityRingPainter>()
        .single;
  }

  testWidgets('the ring fills with primary on a surfaceContainerHigh track', (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final painter = await pumpRing(tester, brightness);
      final scheme = buildSmartLibTheme(brightness).colorScheme;
      expect(painter.fill, scheme.primary, reason: '$brightness fill');
      expect(painter.track, scheme.surfaceContainerHigh, reason: '$brightness track');
      expect(painter.fraction, 0.8);
    }
  });

  testWidgets('a ring wider than the room it gets shrinks to a circle that fits, not an oval', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(),
      home: const Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            child: Center(child: ReliabilityRing(fraction: 0.8, centerLabel: '80%', size: 240)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final painted = find.descendant(
      of: find.byType(ReliabilityRing),
      matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ReliabilityRingPainter),
    );
    expect(tester.getSize(find.byType(ReliabilityRing)), const Size(200, 200));
    expect(tester.getSize(painted), const Size(200, 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ring repaints when only its colours change (the theme switch)', (tester) async {
    final light = await pumpRing(tester, Brightness.light);
    final dark = await pumpRing(tester, Brightness.dark);
    expect(dark.shouldRepaint(light), isTrue);
    expect(light.shouldRepaint(light), isFalse);
  });
}
