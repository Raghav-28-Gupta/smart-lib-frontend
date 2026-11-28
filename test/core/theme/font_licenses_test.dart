import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the Inter and Fraunces licences are on the licence page, read from the bundled OFL files', () async {
    registerFontLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    for (final package in ['Inter', 'Fraunces']) {
      final entry = entries.where((e) => e.packages.contains(package)).single;
      final text = entry.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'), reason: package);
    }
  });
}
