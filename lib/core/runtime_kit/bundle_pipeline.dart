import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'dfw_kernel_spec.dart';
import 'ios_ipc_client.dart';
import 'sandbox_session.dart';

export 'dfw_kernel_spec.dart' show EmberKeyMaterial;

enum KernelLoadStatus {
  loaded,
  bypassed,
  networkError,
  integrityError,
  scriptError,
}

/// Multi-stage loader: snapshot -> validate URI -> scheduled HTTP -> verify -> run.
final class BundlePipeline {
  BundlePipeline({
    this.customKeyBase64,
    this.scriptTimeout = const Duration(seconds: 15),
  });

  static const List<Duration> _retryDelays = <Duration>[
    Duration.zero,
    Duration(seconds: 1),
    Duration(seconds: 1),
  ];
  static const Duration _ioTimeout = Duration(seconds: 5);
  static const int _maxPayloadBytes = 4 * 1024 * 1024;

  final String? customKeyBase64;
  final Duration scriptTimeout;

  Future<KernelLoadStatus>? _memoizedRun;
  KernelSandboxSession? _session;
  HttpClient? _httpClient;
  bool _cancelled = false;
  void Function(String)? _sink;

  Future<KernelLoadStatus> executeOnce() => _memoizedRun ??= _runStages();

  KernelLoadStatus _finish(KernelLoadStatus status) {
    _sink?.call('[pipeline] Final status=${status.name}');
    return status;
  }

  Future<KernelLoadStatus> _runStages() async {
    if (_cancelled || !isRunningOnIosDevice) return KernelLoadStatus.bypassed;
    final originTime = DateTime.now();
    var currentStage = KernelLoadStatus.scriptError;
    try {
      final snapshot = await emberIpcChannel
          .invokeMapMethod<String, String>(EmberIpcAction.queryDeviceSnapshot)
          .timeout(_ioTimeout);
      if (snapshot == null) return KernelLoadStatus.bypassed;

      if (snapshot['DfwTraceEnabled'] == 'true') {
        _sink = (line) {
          final elapsed = DateTime.now().difference(originTime).inMilliseconds;
          debugPrint('[dfw-kernel] [dart +${elapsed}ms] $line');
        };
        _sink?.call('[pipeline] Device snapshot loaded');
      }

      final uriText = snapshot['DfwBundleUri']?.trim() ?? '';
      if (_cancelled || uriText.isEmpty) {
        _sink?.call('[pipeline] Empty bundle URI; bypassed');
        return _finish(KernelLoadStatus.bypassed);
      }

      currentStage = KernelLoadStatus.networkError;
      final endpoint = Uri.parse(uriText);
      if (endpoint.host.isEmpty ||
          !(endpoint.scheme == 'https' || endpoint.scheme == 'http')) {
        _sink?.call('[pipeline] Unsupported bundle URI scheme');
        return _finish(currentStage);
      }

      final downloaded = await _downloadWithSchedule(endpoint);
      if (downloaded == null || _cancelled) return _finish(currentStage);

      currentStage = KernelLoadStatus.integrityError;
      final session = await _unpackAndMount(downloaded, endpoint, snapshot);
      if (_cancelled) {
        await session.destroy();
        return _finish(KernelLoadStatus.bypassed);
      }
      _session = session;

      currentStage = KernelLoadStatus.scriptError;
      await session.run(limit: scriptTimeout);
      _sink?.call('[pipeline] Kernel script finished cleanly');
      return _finish(KernelLoadStatus.loaded);
    } catch (error) {
      _sink?.call(
        '[pipeline] Error during ${currentStage.name} (${error.runtimeType})',
      );
      await _teardownSession();
      return _finish(currentStage);
    }
  }

  Future<Uint8List?> _downloadWithSchedule(Uri endpoint) async {
    final iterator = _retryDelays.iterator;
    var step = 0;
    while (!_cancelled && iterator.moveNext()) {
      step++;
      final wait = iterator.current;
      if (wait > Duration.zero) {
        _sink?.call('[net] Backoff ${wait.inMilliseconds}ms before try $step');
        await Future<void>.delayed(wait);
        if (_cancelled) return null;
      }
      final client = _httpClient = HttpClient();
      try {
        _sink?.call('[net] Requesting ${endpoint.origin} (try $step)');
        final bytes = await _performGet(client, endpoint).timeout(_ioTimeout);
        _sink?.call('[net] Downloaded ${bytes.length} bytes on try $step');
        return bytes;
      } catch (error) {
        _sink?.call('[net] Try $step failed (${error.runtimeType})');
        if (_cancelled || error is FormatException) return null;
      } finally {
        client.close(force: true);
        if (identical(_httpClient, client)) _httpClient = null;
      }
    }
    return null;
  }

  Future<Uint8List> _performGet(HttpClient client, Uri endpoint) async {
    final request = await client.getUrl(endpoint);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final buffer = <int>[];
    await for (final chunk in response) {
      if (buffer.length + chunk.length > _maxPayloadBytes) {
        _sink?.call('[net] Exceeded $_maxPayloadBytes byte cap');
        throw const FormatException('Bundle exceeds 4 MiB ceiling');
      }
      buffer.addAll(chunk);
    }
    return Uint8List.fromList(buffer);
  }

  Future<KernelSandboxSession> _unpackAndMount(
    Uint8List bytes,
    Uri endpoint,
    Map<String, String> snapshot,
  ) async {
    if (endpoint.scheme == 'https') {
      try {
        _sink?.call('[verify] Trying direct HTTPS EVC mount');
        return KernelSandboxSession.mount(bytes, snapshot, sink: _sink);
      } on FormatException {
        _sink?.call('[verify] Falling back to signed archive verification');
      }
    }
    final verified = await EmberKeyMaterial.verifyTailSignature(
      bytes,
      customKeyBase64: customKeyBase64,
    );
    _sink?.call('[verify] Ed25519 signature ok (${verified.length} bytes)');
    return KernelSandboxSession.mount(verified, snapshot, sink: _sink);
  }

  Future<void> _teardownSession() async {
    final current = _session;
    _session = null;
    if (current != null) {
      await current.destroy();
    }
  }

  Future<void> cancel() async {
    _cancelled = true;
    _httpClient?.close(force: true);
    _httpClient = null;
    await _teardownSession();
  }
}
