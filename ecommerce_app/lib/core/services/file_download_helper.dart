import 'dart:typed_data';
import 'file_download_stub.dart'
    if (dart.library.js_interop) 'file_download_web.dart'
    if (dart.library.io) 'file_download_io.dart'
    as impl;

/// Cross-platform helper to trigger browser file download or no-op in tests.
Future<void> triggerFileDownload(
  Uint8List bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) => impl.triggerFileDownload(bytes, filename, mimeType: mimeType);
