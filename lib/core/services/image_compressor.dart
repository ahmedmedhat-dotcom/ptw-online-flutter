import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../logging/error_log.dart';

/// Cross-platform image picker & base64 data-URL helper.
/// Resizes images to max 900px (documents: [documentSide]) and JPEG quality 65 (matching `photo()` in prototype).
abstract final class PtwImageHelper {
  static final ImagePicker _picker = ImagePicker();

  /// A photographed page of text must stay readable when printed on A4.
  static const double documentSide = 1600;

  static Future<String?> pickAndEncodeImage({
    ImageSource source = ImageSource.gallery,
    double maxSide = 900,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: 65,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    final mime = _detectMime(bytes);
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  static String _detectMime(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  static Uint8List? decodeDataUrl(String? dataUrl) {
    if (dataUrl == null || dataUrl.isEmpty) return null;
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } on FormatException catch (e, st) {
      ErrorLog.record('image.decodeDataUrl', e, st);
      return null;
    }
  }
}
