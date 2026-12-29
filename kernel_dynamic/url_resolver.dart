part of 'kernel.dart';

Future<String> _resolvePortalUrl(
  Map<String, String> snapshot,
  Map<String, String> remoteData,
) async {
  final overrideUrl = _verifyCandidateUrl(
    'DfwSandboxPreviewUrl',
    snapshot['DfwSandboxPreviewUrl'] ?? '',
  );
  if (overrideUrl.isNotEmpty) return overrideUrl;

  final cacheDir = snapshot['cacheDir'] ?? '';
  final serverUrl = _verifyCandidateUrl('remote.su', remoteData['su'] ?? '');
  if (serverUrl.isNotEmpty) {
    await _storeSavedTarget(cacheDir, serverUrl);
    return serverUrl;
  }
  return _restoreSavedTarget(cacheDir, snapshot['dfw_prev.savedUrl'] ?? '');
}

String _verifyCandidateUrl(String label, String raw) {
  if (raw.trim().isEmpty) {
    _traceOut?.call('[url] $label empty');
    return '';
  }
  final parsed = _normalizeWebTarget(raw);
  _traceOut?.call(
    parsed.isEmpty ? '[url] Rejected $label' : '[url] Selected $label',
  );
  return parsed;
}

Future<void> _storeSavedTarget(String cacheDir, String url) async {
  if (cacheDir.isEmpty) {
    _traceOut?.call('[cache] No cacheDir; skip save');
    return;
  }
  final targetPath = '$cacheDir/saved_target.txt';
  final token = Random.secure().nextInt(1 << 30);
  final tmpFile = File('$targetPath.$token.part');
  try {
    await tmpFile.writeAsString(url);
    await tmpFile.rename(targetPath);
    _traceOut?.call('[cache] Saved target URL');
  } catch (err) {
    _traceOut?.call('[cache] Save failed (${err.runtimeType})');
    try {
      if (await tmpFile.exists()) await tmpFile.delete();
    } catch (_) {}
  }
}

Future<String> _restoreSavedTarget(String cacheDir, String legacy) async {
  if (cacheDir.isNotEmpty) {
    try {
      final f = File('$cacheDir/saved_target.txt');
      if (await f.exists()) {
        final content = await f.readAsString();
        final ok = _verifyCandidateUrl('disk cache', content);
        if (ok.isNotEmpty) return ok;
      }
    } catch (err) {
      _traceOut?.call('[cache] Read failed (${err.runtimeType})');
    }
  }
  return _verifyCandidateUrl('legacy defaults', legacy);
}

String _normalizeWebTarget(String raw) {
  final text = raw.trim();
  if (RegExp(r'[\s\\\x00-\x1f\x7f]').hasMatch(text)) return '';
  try {
    final u = Uri.parse(text);
    if ((u.scheme != 'http' && u.scheme != 'https') ||
        u.host.isEmpty ||
        u.host.contains('%') ||
        u.userInfo.isNotEmpty ||
        u.port < 1 ||
        u.port > 65535) {
      return '';
    }
    return u.toString();
  } on FormatException {
    return '';
  }
}
