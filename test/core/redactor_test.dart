import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/logging/app_logger.dart';
import 'package:quantachain/core/logging/file_log_sink.dart';
import 'package:quantachain/core/logging/redactor.dart';

void main() {
  test('redacts emails', () {
    expect(
      Redactor.redact('user a.b@example.com signed in'),
      'user [REDACTED_EMAIL] signed in',
    );
  });
  test('redacts bearer tokens and secrets', () {
    final out = Redactor.redact(
      'Authorization: Bearer abc.def.ghi password=hunter2 api_key: XYZ123',
    );
    expect(out.contains('hunter2'), isFalse);
    expect(out.contains('XYZ123'), isFalse);
    expect(out.contains('abc.def.ghi'), isFalse);
  });
  test('masks wallet addresses to first 6 + last 4', () {
    const addr = '0x1234567890abcdef1234567890abcdef12345678';
    expect(Redactor.redact('to $addr'), 'to 0x1234...5678');
  });
  test('redacts MFA code', () {
    expect(Redactor.redact('mfa_code=123456'), contains('[REDACTED]'));
  });

  test('redacts standalone JWT strings', () {
    const jwt =
        'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1MSJ9.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';
    final out = Redactor.redact('session jwt $jwt verified');
    expect(out, 'session jwt [REDACTED_JWT] verified');
    expect(out, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
  });

  test('redacts access_token, refresh_token, otp, and webhook secrets', () {
    final out = Redactor.redact(
      'access_token=tok_access_123 refresh_token: tok_refresh_456 '
      'otp=123456 x-webhook-secret: super-hook-key',
    );
    expect(out, isNot(contains('tok_access_123')));
    expect(out, isNot(contains('tok_refresh_456')));
    expect(out, isNot(contains('123456')));
    expect(out, isNot(contains('super-hook-key')));
    expect(out, contains('access_token=[REDACTED]'));
    expect(out, contains('refresh_token: [REDACTED]'));
    expect(out, contains('otp=[REDACTED]'));
    expect(out, contains('x-webhook-secret: [REDACTED]'));
  });

  test('redacts otpauth URIs with %40 encoded email and secret', () {
    const uri =
        'otpauth://totp/QuantaChain:user%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=QuantaChain';
    final out = Redactor.redact('provisioning $uri');
    expect(out, isNot(contains('user%40example.com')));
    expect(out, isNot(contains('JBSWY3DPEHPK3PXP')));
    expect(out, contains('[REDACTED_EMAIL]'));
    expect(out, contains('secret=[REDACTED]'));
    expect(
      out,
      'provisioning otpauth://totp/QuantaChain:[REDACTED_EMAIL]?secret=[REDACTED]&issuer=QuantaChain',
    );
  });

  test('masks Bitcoin bech32 and base58 addresses', () {
    const bech32 = 'bc1q9x8a2f7k9m3d5p2n8r4k2m7v3q';
    const p2pkh = '1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa';
    const p2sh = '3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy';
    final out = Redactor.redact('btc $bech32 / $p2pkh / $p2sh');
    expect(out, isNot(contains(bech32)));
    expect(out, isNot(contains(p2pkh)));
    expect(out, isNot(contains(p2sh)));
    expect(out, 'btc bc1q9x...7v3q / 1A1zP1...vfNa / 3J98t1...WNLy');
  });

  test('AppLogger writes redacted output through FileLogSink', () async {
    final prev = log.sink;
    final dir = Directory.systemTemp.createTempSync('qc_applogger_');
    final sink = FileLogSink(directory: dir);
    addTearDown(() async {
      await sink.clearLogs();
      if (prev != null) {
        log.attachSink(prev);
      } else {
        log.attachSink(FileLogSink());
      }
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    log.attachSink(sink);
    const email = 'trader.log@example.com';
    const jwt =
        'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1MSJ9.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';

    log.info('signed in $email');
    log.warning('token $jwt');
    log.error('err', Exception('secret=TopSecret99'), StackTrace.current);

    File? logFile;
    var rawText = '';
    for (var i = 0; i < 200; i++) {
      logFile = await sink.latestFile();
      if (logFile != null && logFile.existsSync()) {
        rawText = await logFile.readAsString();
        if (rawText.contains('[INFO]') &&
            rawText.contains('[WARN]') &&
            rawText.contains('[ERROR]')) {
          break;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(logFile, isNotNull);
    expect(rawText, contains('[INFO]'));
    expect(rawText, contains('[WARN]'));
    expect(rawText, contains('[ERROR]'));
    expect(rawText, contains('[REDACTED_EMAIL]'));
    expect(rawText, contains('[REDACTED_JWT]'));
    expect(rawText, contains('secret=[REDACTED]'));
    expect(rawText, isNot(contains(email)));
    expect(rawText, isNot(contains(jwt)));
    expect(rawText, isNot(contains('TopSecret99')));

    final tail = await sink.readRedactedTail(maxLines: 500);
    final tailText = tail.join('\n');
    expect(tail.length, greaterThanOrEqualTo(3));
    expect(tailText, isNot(contains(email)));
    expect(tailText, isNot(contains(jwt)));
    expect(tailText, isNot(contains('TopSecret99')));
    expect(tailText, contains('[REDACTED_EMAIL]'));
    expect(tailText, contains('[REDACTED_JWT]'));
    expect(tailText, contains('secret=[REDACTED]'));
  });
}
