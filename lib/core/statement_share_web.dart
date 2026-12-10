import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

Future<String?> shareStatement(
  Uint8List bytes, {
  required String filename,
  required String mimeType,
  required Rect? origin,
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, name: filename, mimeType: mimeType)],
      fileNameOverrides: [filename],
      downloadFallbackEnabled: true,
      sharePositionOrigin: origin,
    ),
  );
  return null;
}
