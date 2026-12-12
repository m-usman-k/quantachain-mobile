import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'redactor.dart';

/// Rotating file sink: `logs/quantachain_YYYY-MM-DD.log`, max 5 files x 2 MB.
class FileLogSink {
  FileLogSink({
    this.maxFiles = 5,
    this.maxBytes = 2 * 1024 * 1024,
    Directory? directory,
    DateTime Function()? clock,
  }) : _directoryOverride = directory,
       _clock = clock ?? DateTime.now;

  final int maxFiles;
  final int maxBytes;
  final Directory? _directoryOverride;
  final DateTime Function() _clock;

  static final RegExp _pathSeparators = RegExp(r'[/\\]');

  Directory? _dir;
  Future<void> _writeChain = Future<void>.value();

  Future<Directory> _logDir() async {
    if (_dir != null) return _dir!;
    final base = _directoryOverride ?? await getApplicationDocumentsDirectory();
    final dir = _directoryOverride != null
        ? base
        : Directory('${base.path}${Platform.pathSeparator}logs');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return _dir = dir;
  }

  String _name(DateTime t, [int part = 0]) {
    final d =
        '${t.toUtc().year.toString().padLeft(4, '0')}-'
        '${t.toUtc().month.toString().padLeft(2, '0')}-'
        '${t.toUtc().day.toString().padLeft(2, '0')}';
    return part == 0 ? 'quantachain_$d.log' : 'quantachain_$d.$part.log';
  }

  bool _isLogFile(File f) {
    final name = f.path.split(_pathSeparators).last;
    return name.startsWith('quantachain_') && name.endsWith('.log');
  }

  List<File> _listFilesInDir(Directory dir) {
    if (!dir.existsSync()) return const <File>[];
    final files = dir.listSync().whereType<File>().where(_isLogFile).toList();
    files.sort((a, b) {
      final cmp = b.lastModifiedSync().compareTo(a.lastModifiedSync());
      return cmp != 0 ? cmp : b.path.compareTo(a.path);
    });
    return files;
  }

  /// Appends one line sequentially so concurrent logs never race; never throws.
  Future<void> write(String line) {
    final next = _writeChain.then((_) => _writeSerialized(line));
    _writeChain = next.catchError((Object _) {});
    return next;
  }

  Future<void> _writeSerialized(String line) async {
    try {
      final dir = await _logDir();
      final file = File(
        '${dir.path}${Platform.pathSeparator}${_name(_clock())}',
      );
      if (file.existsSync() && file.lengthSync() >= maxBytes) {
        await _rotate(dir, file);
      }
      await file.writeAsString('$line\n', mode: FileMode.append, flush: true);
      await _prune(dir);
    } catch (_) {
      // Logging must never crash the app.
    }
  }

  Future<void> _rotate(Directory dir, File current) async {
    var part = 1;
    File target;
    do {
      target = File(
        '${dir.path}${Platform.pathSeparator}'
        '${_name(_clock(), part)}',
      );
      part++;
    } while (target.existsSync());
    await current.rename(target.path);
  }

  Future<void> _prune(Directory dir) async {
    final files = _listFilesInDir(dir);
    for (final f in files.skip(maxFiles)) {
      if (f.existsSync()) {
        await f.delete();
      }
    }
  }

  /// Lists all `quantachain_*.log` files sorted newest-first; never throws.
  Future<List<File>> listFiles() async {
    try {
      final dir = await _logDir();
      return _listFilesInDir(dir);
    } catch (_) {
      return const <File>[];
    }
  }

  /// Latest log file for the Diagnostics share action, if any.
  Future<File?> latestFile() async {
    final files = await listFiles();
    return files.isEmpty ? null : files.first;
  }

  /// Total size in bytes of all retained `quantachain_*.log` files.
  Future<int> totalSizeBytes() async {
    try {
      final files = await listFiles();
      var total = 0;
      for (final f in files) {
        if (f.existsSync()) {
          total += f.lengthSync();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Reads up to the last [maxLines] lines from the latest log file, redacted.
  Future<List<String>> readRedactedTail({int maxLines = 150}) async {
    if (maxLines <= 0) return const <String>[];
    try {
      final file = await latestFile();
      if (file == null || !file.existsSync()) {
        return const <String>[];
      }
      final lines = await file.readAsLines();
      if (lines.isEmpty) return const <String>[];
      final start = lines.length > maxLines ? lines.length - maxLines : 0;
      return lines.sublist(start).map(Redactor.redact).toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  /// Deletes all retained `quantachain_*.log` files safely.
  Future<void> clearLogs() async {
    final files = await listFiles();
    for (final f in files) {
      try {
        if (f.existsSync()) {
          f.deleteSync();
        }
      } catch (_) {
        // Cleanup must never crash the app.
      }
    }
  }
}
