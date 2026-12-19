import 'dart:io';

Future<String?> loadDesktopServerConfigUrl() async {
  try {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final configFile = File('$exeDir${Platform.pathSeparator}server_config.json');
    if (!await configFile.exists()) return null;
    final raw = await configFile.readAsString();
    final match = RegExp(r'"apiBaseUrl"\s*:\s*"([^"]+)"').firstMatch(raw);
    final url = match?.group(1)?.trim();
    if (url == null || url.isEmpty) return null;
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  } catch (_) {
    return null;
  }
}
