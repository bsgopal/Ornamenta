import 'dart:io';

/// Fast, gzip-compressed local static file server for `build/web`.
///
/// Serves the compiled release bundle (~1.4 MB gzipped `main.dart.js` + local
/// CanvasKit) instead of the 2,241-script DDC debug server, cutting Chrome
/// load times from ~50 seconds down to ~1 second.
///
/// Usage (from `ecommerce_app/`):
///   dart run tool/serve_web.dart 3002
Future<void> main(List<String> args) async {
  final port = args.isNotEmpty ? (int.tryParse(args.first) ?? 3002) : 3002;
  final root = Directory('build/web');
  if (!root.existsSync()) {
    stderr.writeln(
      'Missing build/web directory. Run: flutter build web --release --no-pub --no-web-resources-cdn',
    );
    exitCode = 1;
    return;
  }

  final rootPath = root.resolveSymbolicLinksSync();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  server.autoCompress = true;

  stdout.writeln(
    'Serving compressed Flutter web release at http://localhost:$port (root: $rootPath)',
  );

  await for (final request in server) {
    try {
      await _handleRequest(request, rootPath);
    } catch (e) {
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.write('Static server error: $e');
      await request.response.close();
    }
  }
}

Future<void> _handleRequest(HttpRequest request, String rootPath) async {
  final rawPath = Uri.decodeComponent(request.uri.path);
  final relativePath = rawPath == '/' || rawPath.isEmpty
      ? 'index.html'
      : rawPath.startsWith('/')
          ? rawPath.substring(1)
          : rawPath;

  var candidate = File(
    '$rootPath${Platform.pathSeparator}${relativePath.replaceAll('/', Platform.pathSeparator)}',
  );
  final resolvedCandidate = candidate.existsSync()
      ? candidate.resolveSymbolicLinksSync()
      : '';
  final isInsideRoot = resolvedCandidate.isNotEmpty &&
      (resolvedCandidate == rootPath ||
          resolvedCandidate.startsWith('$rootPath${Platform.pathSeparator}'));

  if (!isInsideRoot || !candidate.existsSync()) {
    // Do not fall back to index.html for missing binary/script assets.
    if (relativePath.contains('.')) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    candidate = File('$rootPath${Platform.pathSeparator}index.html');
  }

  final fileName = candidate.path.split(Platform.pathSeparator).last.toLowerCase();
  final mime = _contentTypeFor(fileName);
  request.response.headers.set(HttpHeaders.contentTypeHeader, mime);

  if (fileName == 'index.html' ||
      fileName == 'flutter_bootstrap.js' ||
      fileName == 'flutter_service_worker.js' ||
      fileName == 'precache_manifest.json' ||
      fileName == 'version.json') {
    request.response.headers.set(
      HttpHeaders.cacheControlHeader,
      'no-cache, must-revalidate',
    );
  } else if (candidate.path.contains('${Platform.pathSeparator}canvaskit${Platform.pathSeparator}')) {
    request.response.headers.set(
      HttpHeaders.cacheControlHeader,
      'public, max-age=86400',
    );
  } else {
    request.response.headers.set(
      HttpHeaders.cacheControlHeader,
      'public, max-age=31536000',
    );
  }

  await request.response.addStream(candidate.openRead());
  await request.response.close();
}

String _contentTypeFor(String name) {
  if (name.endsWith('.html')) return 'text/html; charset=utf-8';
  if (name.endsWith('.js') || name.endsWith('.mjs')) {
    return 'application/javascript; charset=utf-8';
  }
  if (name.endsWith('.wasm')) return 'application/wasm';
  if (name.endsWith('.css')) return 'text/css; charset=utf-8';
  if (name.endsWith('.json') || name.endsWith('.symbols')) {
    return 'application/json; charset=utf-8';
  }
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  if (name.endsWith('.webp')) return 'image/webp';
  if (name.endsWith('.svg')) return 'image/svg+xml';
  if (name.endsWith('.ttf')) return 'font/ttf';
  if (name.endsWith('.otf')) return 'font/otf';
  if (name.endsWith('.woff2')) return 'font/woff2';
  return 'application/octet-stream';
}
