import 'dart:typed_data';

Future<void> triggerFileDownload(
  Uint8List bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) async {
  // Handled natively in Web; non-web test hosts complete cleanly.
}
