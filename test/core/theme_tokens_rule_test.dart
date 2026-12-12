import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no raw Color(0x...) or Colors.* outside lib/core/theme/', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final forbidden = RegExp(r'(Color\s*\(\s*0x[0-9a-fA-F]+|\bColors\.)');
    final violations = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final norm = entity.path.replaceAll('\\', '/');
      if (norm.contains('lib/core/theme/')) continue;

      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || line.startsWith('///')) continue;
        if (forbidden.hasMatch(line)) {
          violations.add('$norm:${i + 1}: $line');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'Theme Token Rule violated outside lib/core/theme/:\n${violations.join('\n')}',
    );
  });
}
