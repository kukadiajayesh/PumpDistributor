import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Compresses [bytes] down to roughly [targetKB] kilobytes for upload —
/// used by the transfer invoice attach flow (`AppState._pickCompressAndUpload`)
/// so a full-resolution camera photo doesn't get uploaded as-is.
///
/// Already-small images are returned untouched. Otherwise this caps the
/// longest edge and steps the JPEG quality down until the result is at or
/// under the target, returning its best attempt if the quality floor is hit
/// first. Compression isn't available on every platform `image_picker`
/// supports (e.g. it can throw on some desktop/web configurations) — that
/// failure is swallowed and the original bytes are returned, so a platform
/// gap here degrades to "uploads a bigger file" rather than blocking the
/// attach entirely.
Future<Uint8List> compressToTargetSize(
  Uint8List bytes, {
  int targetKB = 1024,
}) async {
  final targetBytes = targetKB * 1024;
  if (bytes.lengthInBytes <= targetBytes) return bytes;

  try {
    var quality = 90;
    Uint8List best = bytes;
    while (quality >= 40) {
      final result = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 1600,
        minHeight: 1600,
        quality: quality,
        format: CompressFormat.jpeg,
      );
      best = result;
      if (result.lengthInBytes <= targetBytes) return result;
      quality -= 10;
    }
    return best;
  } catch (_) {
    return bytes;
  }
}
