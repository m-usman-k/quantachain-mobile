import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import 'file_log_sink.dart';
import 'redactor.dart';

/// Wraps `logger` with redaction, console output and a rotating file sink.
class AppLogger {
  AppLogger._();

  static final AppLogger instance = AppLogger._();

  FileLogSink? _sink;
  final Logger _console = Logger(
    printer: SimplePrinter(printTime: false),
    level: kReleaseMode ? Level.info : Level.debug,
  );

  /// Currently attached rotating file log sink, if configured.
  FileLogSink? get sink => _sink;

  void attachSink(FileLogSink sink) => _sink = sink;

  void debug(String message) => _log('DEBUG', message, _console.d);
  void info(String message) => _log('INFO', message, _console.i);
  void warning(String message) => _log('WARN', message, _console.w);
  void error(String message, [Object? error, StackTrace? stack]) {
    final extra = error == null ? '' : ' | $error';
    final trace = stack == null ? '' : '\n$stack';
    _log('ERROR', '$message$extra$trace', _console.e);
  }

  void _log(String level, String message, void Function(String) console) {
    final safe = Redactor.redact(message);
    console(safe);
    final line = '${DateTime.now().toUtc().toIso8601String()} [$level] $safe';
    _sink?.write(line);
  }
}

AppLogger get log => AppLogger.instance;

/// Riverpod provider exposing the active [FileLogSink] for diagnostics tools.
final fileLogSinkProvider = Provider<FileLogSink>(
  (ref) => log.sink ?? FileLogSink(),
);
