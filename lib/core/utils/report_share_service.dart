import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes exported bytes to the documents folder and opens the share sheet.
class ReportShareService {
  const ReportShareService();

  Future<String> saveAndShare({
    required List<int> bytes,
    required String filename,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: filename),
    );
    return file.path;
  }
}

final reportShareServiceProvider = Provider<ReportShareService>(
  (ref) => const ReportShareService(),
);
