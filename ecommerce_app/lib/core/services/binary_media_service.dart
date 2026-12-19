import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../constants/api_constants.dart';
import '../../services/backend_session_service.dart';
import '../net/authed_client.dart';

/// Metadata returned when an image/video is uploaded or listed from the
/// owner Media Library (`catalog.binary_media`).
class MediaLibraryItem {
  const MediaLibraryItem({
    required this.id,
    required this.url,
    this.thumbUrl = '',
    this.mediumUrl = '',
    this.largeUrl = '',
    this.filename = 'media.bin',
    this.contentType = 'image/jpeg',
    this.alt = '',
    this.width = 0,
    this.height = 0,
    this.sizeBytes = 0,
    this.createdAt,
  });

  final String id;
  final String url;
  final String thumbUrl;
  final String mediumUrl;
  final String largeUrl;
  final String filename;
  final String contentType;
  final String alt;
  final int width;
  final int height;
  final int sizeBytes;
  final DateTime? createdAt;

  String get bestThumbUrl => thumbUrl.isNotEmpty ? thumbUrl : url;
  String get bestMediumUrl => mediumUrl.isNotEmpty ? mediumUrl : url;
  String get bestLargeUrl => largeUrl.isNotEmpty ? largeUrl : url;

  factory MediaLibraryItem.fromJson(Map<String, dynamic> json) {
    final base = ApiConstants.baseUrl;
    String resolveRel(Object? raw) {
      final value = (raw ?? '').toString().trim();
      if (value.isEmpty) return '';
      if (value.startsWith('http://') ||
          value.startsWith('https://') ||
          value.startsWith('data:')) {
        return value;
      }
      return value.startsWith('/') ? '$base$value' : '$base/$value';
    }

    final url = resolveRel(json['url']);
    return MediaLibraryItem(
      id: (json['id'] ?? '').toString(),
      url: url,
      thumbUrl: resolveRel(json['thumbUrl']).isNotEmpty
          ? resolveRel(json['thumbUrl'])
          : url,
      mediumUrl: resolveRel(json['mediumUrl']).isNotEmpty
          ? resolveRel(json['mediumUrl'])
          : url,
      largeUrl: resolveRel(json['largeUrl']).isNotEmpty
          ? resolveRel(json['largeUrl'])
          : url,
      filename: (json['filename'] ?? 'media.bin').toString(),
      contentType: (json['contentType'] ?? 'image/jpeg').toString(),
      alt: (json['alt'] ?? '').toString(),
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      sizeBytes: (json['sizeBytes'] ?? json['size'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  MediaLibraryItem copyWith({String? alt, String? filename}) =>
      MediaLibraryItem(
        id: id,
        url: url,
        thumbUrl: thumbUrl,
        mediumUrl: mediumUrl,
        largeUrl: largeUrl,
        filename: filename ?? this.filename,
        contentType: contentType,
        alt: alt ?? this.alt,
        width: width,
        height: height,
        sizeBytes: sizeBytes,
        createdAt: createdAt,
      );
}

/// Uploads images and videos of any web/mobile format (PNG, JPEG, GIF, AVIF,
/// WebP, SVG, BMP, HEIC, MP4, WebM, MOV, AVI) to PostgreSQL (`/api/images` or
/// `/api/images/base64`), generating responsive variants when available and
/// falling back cleanly to a Data URL when offline.
class BinaryMediaService {
  const BinaryMediaService._();

  static final http.Client _authed = AuthedClient();

  static const List<String> allImageExtensions = [
    'png',
    'jpg',
    'jpeg',
    'gif',
    'avif',
    'webp',
    'bmp',
    'svg',
    'heic',
    'heif',
    'ico',
  ];

  static const List<String> allVideoExtensions = [
    'mp4',
    'webm',
    'mov',
    'm4v',
    'avi',
  ];

  static const List<String> allMediaExtensions = [
    ...allImageExtensions,
    ...allVideoExtensions,
  ];

  static String get baseUrl => ApiConstants.baseUrl;

  /// True when [urlOrName] refers to a video asset or data URL.
  static bool isVideo(String urlOrName) {
    final lower = urlOrName.trim().toLowerCase();
    if (lower.startsWith('data:video/')) return true;
    final clean = lower.split('?').first.split('#').first;
    return allVideoExtensions.any((ext) => clean.endsWith('.$ext'));
  }

  /// True when [urlOrData] is an animated/vector image where `ResizeImage`
  /// (`cacheWidth`) should be skipped so animation or vector sharpness stays intact.
  static bool isAnimatedOrVector(String urlOrData) {
    final lower = urlOrData.trim().toLowerCase();
    if (lower.startsWith('data:image/gif') ||
        lower.startsWith('data:image/svg+xml')) {
      return true;
    }
    final clean = lower.split('?').first.split('#').first;
    return clean.endsWith('.gif') || clean.endsWith('.svg');
  }

  /// Infers MIME content type from filename, optional [mimeHint], or file [bytes].
  static String inferContentType(
    String fileName, {
    bool isVideo = false,
    Uint8List? bytes,
    String? mimeHint,
  }) {
    final lower = fileName.trim().toLowerCase();
    if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) return 'video/mp4';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.avi')) return 'video/x-msvideo';
    if (isVideo) return 'video/mp4';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.avif')) return 'image/avif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    if (lower.endsWith('.ico')) return 'image/x-icon';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';

    if (bytes != null && bytes.length >= 6) {
      // GIF87a / GIF89a magic bytes
      if (bytes[0] == 0x47 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x38) {
        return 'image/gif';
      }
      // PNG magic bytes
      if (bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return 'image/png';
      }
      // RIFF....WEBP
      if (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46 &&
          bytes[8] == 0x57 &&
          bytes[9] == 0x45 &&
          bytes[10] == 0x42 &&
          bytes[11] == 0x50) {
        return 'image/webp';
      }
    }

    final hinted = (mimeHint ?? '').trim().toLowerCase();
    if (hinted.contains('/') && hinted != 'application/octet-stream') {
      return hinted;
    }
    return 'image/jpeg';
  }

  /// Stores binary bytes in PostgreSQL via `/api/images` and returns the
  /// canonical URL (with Data URL offline fallback).
  static Future<String> uploadBytes(
    Uint8List bytes,
    String fileName, {
    String? contentType,
    bool isVideo = false,
    String alt = '',
  }) async {
    final item = await uploadBytesDetailed(
      bytes,
      fileName,
      contentType: contentType,
      isVideo: isVideo,
      alt: alt,
    );
    return item.url;
  }

  /// Stores binary bytes and returns full variant & dimension metadata.
  static Future<MediaLibraryItem> uploadBytesDetailed(
    Uint8List bytes,
    String fileName, {
    String? contentType,
    bool isVideo = false,
    String alt = '',
  }) async {
    final detectedVideo = isVideo || BinaryMediaService.isVideo(fileName);
    final mime =
        contentType ?? inferContentType(fileName, isVideo: detectedVideo);
    try {
      final token = await BackendSessionService.ensureFreshToken();
      if (detectedVideo || bytes.length > 512 * 1024) {
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/api/images'),
        );
        if (token != null && token.isNotEmpty) {
          request.headers['Authorization'] = 'Bearer $token';
        }
        if (alt.trim().isNotEmpty) {
          request.fields['alt'] = alt.trim();
        }
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: fileName.isEmpty ? 'media' : fileName,
          ),
        );
        final streamed = await request.send().timeout(
          Duration(seconds: detectedVideo ? 30 : 12),
        );
        final body = await streamed.stream.bytesToString();
        if (streamed.statusCode == 200) {
          final data = jsonDecode(body);
          if (data is Map && data['url'] != null) {
            return MediaLibraryItem.fromJson(data.cast<String, dynamic>());
          }
        }
      }
      final base64Str = base64Encode(bytes);
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/images/base64'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'base64': base64Str,
              'contentType': mime,
              'fileName': fileName,
              if (alt.trim().isNotEmpty) 'alt': alt.trim(),
            }),
          )
          .timeout(Duration(seconds: detectedVideo ? 25 : 8));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['url'] != null) {
          return MediaLibraryItem.fromJson(data.cast<String, dynamic>());
        }
      }
    } catch (_) {
      // Fall back to Data URL when offline or if DB is temporarily unreachable.
    }
    final fallbackUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    return MediaLibraryItem(
      id: '',
      url: fallbackUrl,
      thumbUrl: fallbackUrl,
      mediumUrl: fallbackUrl,
      largeUrl: fallbackUrl,
      filename: fileName.isEmpty ? 'media.bin' : fileName,
      contentType: mime,
      alt: alt.trim(),
      sizeBytes: bytes.length,
    );
  }

  /// Fetches uploaded media assets from `/api/v1/owner/media-library`.
  static Future<List<MediaLibraryItem>> listMediaLibrary({
    String search = '',
    int limit = 120,
  }) async {
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) return const [];
    final uri = Uri.parse('$baseUrl/api/v1/owner/media-library').replace(
      queryParameters: {
        'limit': '$limit',
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    try {
      final resp = await _authed.get(uri).timeout(ApiConstants.timeout);
      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map || decoded['items'] is! List) return const [];
      return [
        for (final raw in decoded['items'] as List)
          if (raw is Map) MediaLibraryItem.fromJson(raw.cast<String, dynamic>()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Updates alt text or filename on a media asset.
  static Future<bool> updateMediaAlt(
    String id, {
    String? alt,
    String? filename,
  }) async {
    if (id.trim().isEmpty) return false;
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) return false;
    try {
      final resp = await _authed
          .patch(
            Uri.parse('$baseUrl/api/v1/owner/media-library/$id'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              if (alt != null) 'alt': alt.trim(),
              if (filename != null) 'filename': filename.trim(),
            }),
          )
          .timeout(ApiConstants.timeout);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Deletes an uploaded media asset and its generated variants.
  static Future<bool> deleteMedia(String id) async {
    if (id.trim().isEmpty) return false;
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) return false;
    try {
      final resp = await _authed
          .delete(Uri.parse('$baseUrl/api/v1/owner/media-library/$id'))
          .timeout(ApiConstants.timeout);
      return resp.statusCode == 204 || resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
