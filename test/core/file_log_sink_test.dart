import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/logging/app_logger.dart';
import 'package:quantachain/core/logging/file_log_sink.dart';

String _basename(File f) => f.path.split(RegExp(r'[/\\]')).last;

Directory _createTempLogDir(String prefix) {
  final dir = Directory.systemTemp.createTempSync(prefix);
  addTearDown(() {
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });
  return dir;
}

void main() {
  group('FileLogSink', () {
    test('writes, rotates and keeps at most maxFiles', () async {
      final dir = _createTempLogDir('qc_log_rotate_');
      final sink = FileLogSink(maxFiles: 3, maxBytes: 50, directory: dir);
      for (var i = 0; i < 20; i++) {
        await sink.write('line number $i with some padding text');
      }
      final files = await sink.listFiles();
      expect(files.length, lessThanOrEqualTo(3));
      expect(files.isNotEmpty, isTrue);
    });

    test(
      'latestFile and listFiles ignore unrelated files and sort newest-first',
      () async {
        final dir = _createTempLogDir('qc_log_filter_');
        final olderLog = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-23.log',
        )..writeAsStringSync('older\n');
        olderLog.setLastModifiedSync(DateTime.utc(2026, 11, 23, 10));

        final newerLog = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-24.log',
        )..writeAsStringSync('newer\n');
        newerLog.setLastModifiedSync(DateTime.utc(2026, 11, 24, 10));

        final unrelated = File('${dir.path}${Platform.pathSeparator}other.txt')
          ..writeAsStringSync('ignore me\n');
        unrelated.setLastModifiedSync(DateTime.utc(2026, 11, 25, 10));

        final wrongPrefix = File(
          '${dir.path}${Platform.pathSeparator}backup_quantachain_2026-11-24.log',
        )..writeAsStringSync('wrong prefix\n');
        wrongPrefix.setLastModifiedSync(DateTime.utc(2026, 11, 25, 11));

        final wrongExt = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-24.txt',
        )..writeAsStringSync('wrong ext\n');
        wrongExt.setLastModifiedSync(DateTime.utc(2026, 11, 25, 12));

        final sink = FileLogSink(directory: dir);
        final files = await sink.listFiles();
        expect(files.map(_basename).toList(), <String>[
          'quantachain_2026-11-24.log',
          'quantachain_2026-11-23.log',
        ]);

        final latest = await sink.latestFile();
        expect(latest, isNotNull);
        expect(_basename(latest!), 'quantachain_2026-11-24.log');
      },
    );

    test(
      'latestFile returns null and listFiles is empty when no logs exist',
      () async {
        final dir = _createTempLogDir('qc_log_empty_');
        File(
          '${dir.path}${Platform.pathSeparator}other.txt',
        ).writeAsStringSync('not a log\n');

        final sink = FileLogSink(directory: dir);
        expect(await sink.listFiles(), isEmpty);
        expect(await sink.latestFile(), isNull);
        expect(await sink.totalSizeBytes(), 0);
        expect(await sink.readRedactedTail(), isEmpty);
      },
    );

    test(
      'totalSizeBytes returns accurate byte sum of log files only',
      () async {
        final dir = _createTempLogDir('qc_log_size_');
        const contentA = 'first log line\n';
        const contentB = 'second log file line with extra bytes\n';
        File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-23.log',
        ).writeAsStringSync(contentA);
        File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-24.log',
        ).writeAsStringSync(contentB);
        File(
          '${dir.path}${Platform.pathSeparator}other.txt',
        ).writeAsStringSync('should not be counted in log bytes');

        final sink = FileLogSink(directory: dir);
        final expectedBytes =
            utf8.encode(contentA).length + utf8.encode(contentB).length;
        expect(await sink.totalSizeBytes(), expectedBytes);
      },
    );

    test(
      'readRedactedTail limits line count and redacts secrets, emails, JWTs, and addresses',
      () async {
        final dir = _createTempLogDir('qc_log_tail_');
        final logFile = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-24.log',
        );
        final rawLines = <String>[
          'old line 1 should be truncated',
          'old line 2 should be truncated',
          'old line 3 should be truncated',
          'auth: Authorization: Bearer raw_bearer_secret_999',
          'header: Bearer standalone_bearer_secret_888',
          'login failed for trader.jane@quantachain.example',
          'jwt: eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1MSJ9.abcDEF123_sig',
          'creds: password=hunter2 api_key=XYZ123',
          'transfer to 0x1234567890abcdef1234567890abcdef12345678',
        ];
        logFile.writeAsStringSync('${rawLines.join('\n')}\n');

        final sink = FileLogSink(directory: dir);
        final tail = await sink.readRedactedTail(maxLines: 6);
        expect(tail.length, 6);

        final joined = tail.join('\n');
        expect(joined, isNot(contains('old line 1')));
        expect(joined, isNot(contains('raw_bearer_secret_999')));
        expect(joined, isNot(contains('standalone_bearer_secret_888')));
        expect(joined, isNot(contains('trader.jane@quantachain.example')));
        expect(joined, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
        expect(joined, isNot(contains('hunter2')));
        expect(joined, isNot(contains('XYZ123')));
        expect(
          joined,
          isNot(contains('0x1234567890abcdef1234567890abcdef12345678')),
        );

        expect(joined, contains('Authorization: [REDACTED]'));
        expect(joined, contains('Bearer [REDACTED]'));
        expect(joined, contains('[REDACTED_EMAIL]'));
        expect(joined, contains('[REDACTED_JWT]'));
        expect(joined, contains('password=[REDACTED]'));
        expect(joined, contains('api_key=[REDACTED]'));
        expect(joined, contains('0x1234...5678'));
      },
    );

    test(
      'clearLogs deletes all quantachain_*.log files and preserves other.txt',
      () async {
        final dir = _createTempLogDir('qc_log_clear_');
        final log1 = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-23.log',
        )..writeAsStringSync('log 1\n');
        final log2 = File(
          '${dir.path}${Platform.pathSeparator}quantachain_2026-11-24.log',
        )..writeAsStringSync('log 2\n');
        final other = File('${dir.path}${Platform.pathSeparator}other.txt')
          ..writeAsStringSync('keep me\n');

        final sink = FileLogSink(directory: dir);
        expect((await sink.listFiles()).length, 2);

        await sink.clearLogs();

        expect(log1.existsSync(), isFalse);
        expect(log2.existsSync(), isFalse);
        expect(other.existsSync(), isTrue);
        expect(await sink.listFiles(), isEmpty);
        expect(await sink.latestFile(), isNull);
        expect(await sink.totalSizeBytes(), 0);
      },
    );

    test('AppLogger.sink and fileLogSinkProvider expose attached sink', () {
      final dir = _createTempLogDir('qc_log_provider_');
      final customSink = FileLogSink(directory: dir);

      final defaultContainer = ProviderContainer();
      addTearDown(defaultContainer.dispose);
      expect(defaultContainer.read(fileLogSinkProvider), isA<FileLogSink>());

      log.attachSink(customSink);
      expect(log.sink, same(customSink));

      final attachedContainer = ProviderContainer();
      addTearDown(attachedContainer.dispose);
      expect(attachedContainer.read(fileLogSinkProvider), same(customSink));
    });
  });
}
