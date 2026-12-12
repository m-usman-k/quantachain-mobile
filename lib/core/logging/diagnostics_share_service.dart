import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app_logger.dart';
import 'file_log_sink.dart';
import 'redactor.dart';

/// Non-sensitive diagnostic snapshot metadata included in exported log bundles.
@immutable
class DiagnosticsBundleSummary {
  const DiagnosticsBundleSummary({
    required this.appVersion,
    required this.environmentMode,
    required this.gatewayConnection,
    required this.freshnessStatus,
    required this.realtimeStatus,
    required this.pushAvailable,
    required this.notificationsEnabled,
    required this.generatedAtUtc,
  });

  final String appVersion;
  final String environmentMode;
  final String gatewayConnection;
  final String freshnessStatus;
  final String realtimeStatus;
  final bool pushAvailable;
  final bool notificationsEnabled;
  final DateTime generatedAtUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiagnosticsBundleSummary &&
          runtimeType == other.runtimeType &&
          appVersion == other.appVersion &&
          environmentMode == other.environmentMode &&
          gatewayConnection == other.gatewayConnection &&
          freshnessStatus == other.freshnessStatus &&
          realtimeStatus == other.realtimeStatus &&
          pushAvailable == other.pushAvailable &&
          notificationsEnabled == other.notificationsEnabled &&
          generatedAtUtc == other.generatedAtUtc;

  @override
  int get hashCode => Object.hash(
    appVersion,
    environmentMode,
    gatewayConnection,
    freshnessStatus,
    realtimeStatus,
    pushAvailable,
    notificationsEnabled,
    generatedAtUtc,
  );
}

/// Metadata describing a redacted diagnostics bundle written and handed to share_plus.
@immutable
class SharedDiagnosticsResult {
  const SharedDiagnosticsResult({
    required this.filePath,
    required this.bytesCount,
    required this.shared,
    required this.hadLogEntries,
  });

  final String filePath;
  final int bytesCount;
  final bool shared;
  final bool hadLogEntries;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SharedDiagnosticsResult &&
          runtimeType == other.runtimeType &&
          filePath == other.filePath &&
          bytesCount == other.bytesCount &&
          shared == other.shared &&
          hadLogEntries == other.hadLogEntries;

  @override
  int get hashCode => Object.hash(filePath, bytesCount, shared, hadLogEntries);
}

/// Exports a guaranteed-redacted diagnostics summary + runtime log tail to the OS share sheet.
abstract interface class DiagnosticsShareService {
  Future<SharedDiagnosticsResult> shareDiagnostics(
    DiagnosticsBundleSummary summary,
  );
}

/// Default [DiagnosticsShareService] backed by [FileLogSink], `path_provider`, and `share_plus`.
class DeviceDiagnosticsShareService implements DiagnosticsShareService {
  DeviceDiagnosticsShareService({
    required FileLogSink sink,
    Future<Directory> Function()? tempDirProvider,
    Future<void> Function(String filePath, String subject)? shareFile,
  }) : _sink = sink,
       _tempDirProvider = tempDirProvider ?? getTemporaryDirectory,
       _shareFile = shareFile ?? _defaultShareFile;

  final FileLogSink _sink;
  final Future<Directory> Function() _tempDirProvider;
  final Future<void> Function(String filePath, String subject) _shareFile;

  static Future<void> _defaultShareFile(String filePath, String subject) async {
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[XFile(filePath)], subject: subject),
    );
  }

  @override
  Future<SharedDiagnosticsResult> shareDiagnostics(
    DiagnosticsBundleSummary summary,
  ) async {
    final redactedLines = await _sink.readRedactedTail(maxLines: 500);
    final hadLogEntries = redactedLines.isNotEmpty;

    final utc = summary.generatedAtUtc.toUtc();
    final dateStamp =
        '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';

    final buffer = StringBuffer()
      ..writeln('=== QuantaChain Diagnostics ===')
      ..writeln('App Version: ${Redactor.redact(summary.appVersion)}')
      ..writeln('Environment: ${Redactor.redact(summary.environmentMode)}')
      ..writeln('Gateway: ${Redactor.redact(summary.gatewayConnection)}')
      ..writeln('Freshness: ${Redactor.redact(summary.freshnessStatus)}')
      ..writeln('Realtime: ${Redactor.redact(summary.realtimeStatus)}')
      ..writeln('Push Available: ${summary.pushAvailable}')
      ..writeln('OS Notifications Enabled: ${summary.notificationsEnabled}')
      ..writeln('Generated UTC: ${utc.toIso8601String()}')
      ..writeln('=== Runtime Logs (Redacted) ===');

    if (hadLogEntries) {
      for (final line in redactedLines) {
        buffer.writeln(Redactor.redact(line));
      }
    } else {
      buffer.writeln('No runtime log entries recorded yet.');
    }

    final dir = await _tempDirProvider();
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }

    final file = File(
      '${dir.path}${Platform.pathSeparator}quantachain_diagnostics_$dateStamp.log',
    );
    final bytes = utf8.encode(buffer.toString());
    await file.writeAsBytes(bytes, flush: true);

    final subject = 'QuantaChain Diagnostics ($dateStamp)';
    await _shareFile(file.path, subject);

    return SharedDiagnosticsResult(
      filePath: file.path,
      bytesCount: bytes.length,
      shared: true,
      hadLogEntries: hadLogEntries,
    );
  }
}

/// Riverpod provider exposing [DiagnosticsShareService] for Settings diagnostics and tests.
final diagnosticsShareServiceProvider = Provider<DiagnosticsShareService>(
  (ref) => DeviceDiagnosticsShareService(sink: ref.watch(fileLogSinkProvider)),
);
