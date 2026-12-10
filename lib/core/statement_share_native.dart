import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<String?> shareStatement(
  Uint8List bytes, {
  required String filename,
  required String mimeType,
  required Rect? origin,
}) async {
  // The Linux plugin does not support sharing files. Save a local copy instead.
  if (defaultTargetPlatform == TargetPlatform.linux) {
    final documents = await getApplicationDocumentsDirectory();
    final exports = Directory.fromUri(documents.uri.resolve('ITE Bank/'));
    await exports.create(recursive: true);
    final folder = await exports.createTemp('statement-');
    final file = File.fromUri(folder.uri.resolve(filename));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
  final cache = await getTemporaryDirectory();
  final temporary = await cache.createTemp('statement-');
  try {
    final file = File.fromUri(temporary.uri.resolve(filename));
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        sharePositionOrigin: origin,
      ),
    );
  } finally {
    // Android shares its own cached copy; on iOS the sheet reports completion.
    try {
      await temporary.delete(recursive: true);
    } on FileSystemException {
      // The OS may already have purged the app cache.
    }
  }
  return null;
}
