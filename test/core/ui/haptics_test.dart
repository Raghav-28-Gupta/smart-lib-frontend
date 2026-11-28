import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/ui/haptics.dart';

/// What the platform channel is told, and the order of the haptic and the action.
final _events = <String>[];
final _calls = <MethodCall>[];

void _mockPlatform({Object? Function(MethodCall call)? onCall}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    _calls.add(call);
    _events.add('haptic');
    return onCall?.call(call);
  });
}

void main() {
  setUp(() {
    _events.clear();
    _calls.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('confirmHaptic sends a light impact then runs the action once', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      _calls.add(call);
      _events.add('haptic');
      return null;
    });
    var counter = 0;
    final callback = confirmHaptic(() {
      _events.add('action');
      counter++;
    });

    expect(callback, isNotNull);
    expect(_calls, isEmpty, reason: 'nothing fires until the control is used');
    callback!();
    await tester.pump();

    expect(_calls, hasLength(1));
    expect(_calls.single, isMethodCall('HapticFeedback.vibrate', arguments: 'HapticFeedbackType.lightImpact'));
    expect(counter, 1);
    expect(_events, ['haptic', 'action']);
  });

  test('confirmHaptic(null) and selectionHaptic(null) stay null', () {
    expect(confirmHaptic(null), isNull);
    expect(selectionHaptic(null), isNull);
    expect(selectionHapticValue<String>(null), isNull);
  });

  testWidgets('selectionHaptic sends a selection click then runs the action once', (tester) async {
    _mockPlatform();
    var counter = 0;
    selectionHaptic(() => counter++)!();
    await tester.pump();

    expect(_calls, hasLength(1));
    expect(_calls.single, isMethodCall('HapticFeedback.vibrate', arguments: 'HapticFeedbackType.selectionClick'));
    expect(counter, 1);
  });

  testWidgets('selectionHapticValue sends a selection click and passes the value to the callback once', (tester) async {
    _mockPlatform();
    final seen = <String>[];
    final callback = selectionHapticValue<String>(seen.add);

    expect(callback, isNotNull);
    callback!('s3');
    await tester.pump();

    expect(_calls, hasLength(1));
    expect(_calls.single, isMethodCall('HapticFeedback.vibrate', arguments: 'HapticFeedbackType.selectionClick'));
    expect(seen, ['s3']);
  });

  testWidgets('every tap fires its own tick and runs the action once', (tester) async {
    _mockPlatform();
    var counter = 0;
    final callback = confirmHaptic(() => counter++)!;
    callback();
    callback();
    await tester.pump();

    expect(_calls, hasLength(2));
    expect(counter, 2);
  });

  testWidgets(
    'on Windows nothing is sent to the platform, and the action still runs once',
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
    (tester) async {
      _mockPlatform();
      var confirmed = 0, selected = 0;
      final picked = <int>[];
      confirmHaptic(() => confirmed++)!();
      selectionHaptic(() => selected++)!();
      selectionHapticValue<int>(picked.add)!(7);
      await tester.pump();

      expect(_calls, isEmpty);
      expect([confirmed, selected, picked], [1, 1, [7]]);
    },
  );

  testWidgets(
    'on every other platform the tick is sent',
    variant: TargetPlatformVariant({...TargetPlatform.values}..remove(TargetPlatform.windows)),
    (tester) async {
      _mockPlatform();
      confirmHaptic(() {})!();
      await tester.pump();
      expect(_calls, hasLength(1));
    },
  );

  testWidgets('a platform error is swallowed and the action still runs once', (tester) async {
    _mockPlatform(onCall: (call) => throw PlatformException(code: 'no-vibrator'));
    var counter = 0;
    confirmHaptic(() => counter++)!();
    selectionHaptic(() => counter++)!();
    await tester.pump();

    expect(_calls, hasLength(2));
    expect(counter, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a missing platform plugin is swallowed too', (tester) async {
    // No mock handler at all: the channel answers nothing, as on a platform
    // without the plugin.
    var counter = 0;
    confirmHaptic(() => counter++)!();
    await tester.pump();

    expect(counter, 1);
    expect(tester.takeException(), isNull);
  });
}
