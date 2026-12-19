import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

/// Saves exported files on desktop/mobile using the native Save dialog.
Future<void> triggerFileDownload(
  Uint8List bytes,
  String filename, {
  String mimeType = 'application/octet-stream',
}) async {
  try {
    await FilePicker.saveFile(
      dialogTitle: 'Save $filename',
      fileName: filename,
      bytes: bytes,
      mimeType: mimeType,
    );
  } on MissingPluginException {
    // Test hosts without native platform channels complete cleanly.
  } on UnimplementedError {
    // Test hosts without saveFile support complete cleanly.
  }
}
