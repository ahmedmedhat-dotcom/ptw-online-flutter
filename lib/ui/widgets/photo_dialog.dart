import 'package:flutter/material.dart' hide Text, TextField;

import '../../core/i18n/tr.dart';
import '../../core/i18n/tr_widgets.dart';
import '../../core/services/image_compressor.dart';

/// Shows an attached photo large, with zoom.
Future<void> showPhotoDialog(BuildContext context, String dataUrl) {
  final bytes = PtwImageHelper.decodeDataUrl(dataUrl);
  const unreadable = Padding(
    padding: EdgeInsets.all(24),
    child: Text('This photo could not be read.'),
  );
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: tr('Close'),
            onPressed: () => Navigator.pop(ctx),
            icon: const Icon(Icons.close),
          ),
          Flexible(
            child: bytes == null
                ? unreadable
                : InteractiveViewer(
                    maxScale: 6,
                    child: Image.memory(
                      bytes,
                      errorBuilder: (_, __, ___) => unreadable,
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}
