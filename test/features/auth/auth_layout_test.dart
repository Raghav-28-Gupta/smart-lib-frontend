import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/theme/smartlib_theme.dart';
import 'package:smartlib_frontend/features/auth/auth_layout.dart';

void main() {
  testWidgets('AuthLayout keeps the brand header and the 420 cap for any children', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);

    // AuthLayout is a plain widget: it needs no ProviderScope, so there is no repository to mock.
    await tester.pumpWidget(MaterialApp(
      theme: buildSmartLibTheme(),
      home: const AuthLayout(children: [Text('x')]),
    ));
    await tester.pumpAndSettle();

    // The brand header is there above the children.
    expect(find.text('SmartLib'), findsOneWidget);
    expect(find.text('Central Library · Thapar Institute'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book), findsOneWidget);

    // At 1200 the stretched column is exactly the cap: not narrower (a shrunken
    // cap or a collapsed column), and not wider.
    expect(kAuthFormMaxWidth, 420);
    final column = find.ancestor(of: find.text('x'), matching: find.byType(Column)).first;
    expect(tester.getSize(column).width, closeTo(kAuthFormMaxWidth, 0.01));
  });

  testWidgets('AuthErrorBanner shows its message in the error colours and is a live region', (tester) async {
    // The handle has to be disposed inside the body: the framework checks for it
    // before the tear-downs run.
    final semantics = tester.ensureSemantics();
    try {
      // Plain widget too: no ProviderScope, so no repository to mock.
      await tester.pumpWidget(MaterialApp(
        theme: buildSmartLibTheme(),
        home: const Scaffold(body: AuthErrorBanner(message: 'That email and password.')),
      ));

      expect(find.text('That email and password.'), findsOneWidget);
      final scheme = buildSmartLibTheme().colorScheme;
      final box = tester.widget<Container>(find.ancestor(of: find.text('That email and password.'), matching: find.byType(Container)).first);
      expect((box.decoration! as BoxDecoration).color, scheme.errorContainer);
      expect(tester.widget<Text>(find.text('That email and password.')).style!.color, scheme.onErrorContainer);

      // A new error is announced to a screen reader.
      final node = tester.getSemantics(find.text('That email and password.'));
      expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      expect(node.label, 'That email and password.');
    } finally {
      semantics.dispose();
    }
  });
}
