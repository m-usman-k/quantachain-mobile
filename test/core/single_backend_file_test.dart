import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'no URL, Dio(, WebSocketChannel, or SupabaseClient outside core/backend/',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final forbidden = RegExp(
        r'(https?://|wss?://|Dio\s*\(|WebSocketChannel|SupabaseClient)',
      );
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final norm = entity.path.replaceAll('\\', '/');
        if (norm.contains('lib/core/backend/')) continue;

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
            'External interface rule (§5) violated:\n${violations.join('\n')}',
      );
    },
  );
}
