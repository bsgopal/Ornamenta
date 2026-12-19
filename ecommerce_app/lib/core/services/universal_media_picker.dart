import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'binary_media_service.dart';

/// Picked media item from any supported image or video format.
class PickedMediaItem {
  const PickedMediaItem({
    required this.name,
    required this.bytes,
    required this.contentType,
    required this.isVideo,
  });

  final String name;
  final Uint8List bytes;
  final String contentType;
  final bool isVideo;
}

/// Cross-platform multi-format picker allowing PNG, JPEG, GIF, AVIF, WebP,
/// SVG, BMP, HEIC, MP4, WebM, MOV, AVI across Web, Desktop, and Mobile.
class UniversalMediaPicker {
  const UniversalMediaPicker._();

  static Future<List<PickedMediaItem>> pick({
    bool allowMultiple = true,
    bool allowImages = true,
    bool allowVideos = true,
  }) async {
    final allowed = <String>[
      if (allowImages) ...BinaryMediaService.allImageExtensions,
      if (allowVideos) ...BinaryMediaService.allVideoExtensions,
    ];
    final List<PlatformFile> files;
    if (allowMultiple) {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowed,
      );
    } else {
      final one = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: allowed,
      );
      files = one == null ? const [] : [one];
    }
    if (files.isEmpty) return const [];

    final picked = <PickedMediaItem>[];
    for (final file in files) {
      Uint8List bytes;
      try {
        bytes = await file.readAsBytes();
      } catch (_) {
        continue;
      }
      if (bytes.isEmpty) continue;
      final rawName = file.name.isEmpty ? 'media' : file.name;
      final isVideo =
          BinaryMediaService.isVideo(rawName) ||
          (file.xFile.mimeType?.toLowerCase().startsWith('video/') ?? false);
      final contentType = BinaryMediaService.inferContentType(
        rawName,
        isVideo: isVideo,
        bytes: bytes,
        mimeHint: file.xFile.mimeType,
      );
      final name = !rawName.contains('.') && contentType == 'image/gif'
          ? '$rawName.gif'
          : rawName;
      picked.add(
        PickedMediaItem(
          name: name,
          bytes: bytes,
          contentType: contentType,
          isVideo: isVideo,
        ),
      );
    }
    return picked;
  }

  static Future<List<String>> pickAndUpload({
    bool allowMultiple = true,
    bool allowImages = true,
    bool allowVideos = true,
  }) async {
    final items = await pick(
      allowMultiple: allowMultiple,
      allowImages: allowImages,
      allowVideos: allowVideos,
    );
    if (items.isEmpty) return const [];
    final urls = <String>[];
    for (final item in items) {
      final url = await BinaryMediaService.uploadBytes(
        item.bytes,
        item.name,
        contentType: item.contentType,
        isVideo: item.isVideo,
      );
      urls.add(url);
    }
    return urls;
  }
}
