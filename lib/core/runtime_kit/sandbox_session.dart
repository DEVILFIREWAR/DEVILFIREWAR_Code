import 'dart:async';
import 'dart:io';

import 'package:dart_eval/dart_eval.dart' show Program, Runtime;
import 'package:dart_eval/dart_eval_bridge.dart';
import 'package:dart_eval/dart_eval_security.dart';
import 'package:dart_eval/stdlib/core.dart' show $Future;
import 'package:flutter/services.dart';

import 'audio_lease_bus.dart';
import 'dfw_kernel_spec.dart';
import 'ios_ipc_client.dart';

export 'dfw_kernel_spec.dart' show dfwEvalEntry, dfwEvalLibrary, dfwEvalNamespace;

/// Counts down an execution budget across arbitrary pause/resume segments.
final class SandboxDeadline {
  SandboxDeadline({
    required Duration initialBudget,
    required this.onTimeout,
    this.sink,
  }) : _remaining = initialBudget;

  final VoidCallback onTimeout;
  final void Function(String)? sink;

  Duration _remaining;
  DateTime? _segmentStart;
  Timer? _countdown;
  bool _finished = false;

  void startOrResume() {
    if (_finished) return;
    _countdown?.cancel();
    _segmentStart = DateTime.now();
    sink?.call('[deadline] Active window=${_remaining.inMilliseconds}ms');
    if (_remaining <= Duration.zero) {
      _finished = true;
      onTimeout();
      return;
    }
    _countdown = Timer(_remaining, () {
      if (!_finished) {
        _finished = true;
        onTimeout();
      }
    });
  }

  void suspend() {
    if (_finished) return;
    _countdown?.cancel();
    _countdown = null;
    final started = _segmentStart;
    if (started != null) {
      final used = DateTime.now().difference(started);
      _remaining = _remaining > used ? _remaining - used : Duration.zero;
      _segmentStart = null;
    }
    sink?.call('[deadline] Suspended (${_remaining.inMilliseconds}ms left)');
  }

  void dispose() {
    _finished = true;
    _countdown?.cancel();
    _countdown = null;
    _segmentStart = null;
  }
}

/// Bridges an isolated EVC runtime session to native iOS IPC actions.
final class HostCapabilityBinder {
  HostCapabilityBinder(this._vm, {this.sink});

  static int _counter = 0;
  static HostCapabilityBinder? _registeredOwner;

  final Runtime _vm;
  final void Function(String)? sink;
  final String _sessionTag =
      'dfw-${DateTime.now().microsecondsSinceEpoch}-${_counter++}';

  bool _terminated = false;
  bool _portalVisible = false;
  AudioMuteLease? _bgmLease;
  EvalCallable? _messageSink;
  Future<int>? _attFuture;
  void Function(bool paused)? onTrackingPauseChanged;

  bool get isRoutingWebMessages =>
      identical(_registeredOwner, this) && _messageSink != null;

  Map<String, Function> buildApiMap() => <String, Function>{
    'promptTracking': _promptTracking,
    'initFbSdk': _initFbSdk,
    'openPortal': _openPortal,
    'setMessageSink': _setMessageSink,
    'silenceBgm': _silenceBgm,
    'restoreBgm': _restoreBgm,
  };

  void _guardActive() {
    if (_terminated) {
      throw StateError('Kernel session already terminated');
    }
  }

  Future<int> _promptTracking() {
    _guardActive();
    return _attFuture ??= _invokeTrackingDialog();
  }

  Future<int> _invokeTrackingDialog() async {
    if (!isRunningOnIosDevice) return 0;
    onTrackingPauseChanged?.call(true);
    try {
      final result = await emberIpcChannel.invokeMethod<int>(
        EmberIpcAction.promptAttDialog,
      );
      return result ?? 0;
    } catch (error) {
      sink?.call('[att] Dialog error (${error.runtimeType}); returning 0');
      return 0;
    } finally {
      onTrackingPauseChanged?.call(false);
    }
  }

  Future<String> _initFbSdk(String fbId, String fbToken) async {
    _guardActive();
    try {
      if (isRunningOnIosDevice) {
        await emberIpcChannel.invokeMethod<void>(
          EmberIpcAction.activateFbAnalytics,
          <String, String>{'fbId': fbId, 'fbToken': fbToken},
        );
      }
      return '';
    } on PlatformException catch (err) {
      return err.code;
    }
  }

  Future<void> _silenceBgm() async {
    _guardActive();
    _bgmLease ??= AudioLeaseBus.shared.acquireSilence(this);
  }

  Future<void> _restoreBgm() async {
    _guardActive();
    _releaseLease();
  }

  void _releaseLease() {
    final lease = _bgmLease;
    _bgmLease = null;
    lease?.release();
  }

  Future<void> _openPortal(String address, Map chrome, String bootstrapJs) async {
    _guardActive();
    _ensureIpcSubscription();
    _portalVisible = true;
    try {
      await EmberPortalGateway.showPortalWeb(
        sessionTag: _sessionTag,
        address: address,
        chrome: chrome,
        bootstrapJs: bootstrapJs,
      );
    } catch (error) {
      _releaseLease();
      final tag = error is PlatformException ? error.code : error.runtimeType;
      sink?.call('[portal] Present failed ($tag); restored BGM');
      rethrow;
    }
  }

  void _setMessageSink(EvalCallable handler) {
    _guardActive();
    _messageSink = handler;
    _ensureIpcSubscription();
  }

  void _ensureIpcSubscription() {
    if (identical(_registeredOwner, this)) return;
    _registeredOwner = this;
    sink?.call('[ipc] Listening on ${emberIpcChannel.name}');
    emberIpcChannel.setMethodCallHandler((call) async {
      if (_terminated) return null;
      if (call.method == EmberIpcAction.notifyPortalClosed) {
        if (call.arguments == _sessionTag) {
          _portalVisible = false;
          _releaseLease();
          sink?.call('[portal] Closed; restored BGM');
        }
        return null;
      }
      if (call.method != EmberIpcAction.dispatchPortalMessage) {
        throw MissingPluginException(call.method);
      }
      final args = call.arguments;
      final handler = _messageSink;
      if (args is! Map || handler == null) {
        sink?.call('[ipc] Ignored message (bad payload or no sink)');
        return null;
      }
      final reply = handler.call(
        _vm,
        null,
        _vm.wrap(args, recursive: true),
        null,
        1,
      );
      return reply?.$reified;
    });
  }

  void shutdown() {
    if (_terminated) return;
    _terminated = true;
    _messageSink = null;
    _releaseLease();
    if (identical(_registeredOwner, this)) {
      _registeredOwner = null;
      emberIpcChannel.setMethodCallHandler(null);
    }
    if (_portalVisible) {
      _portalVisible = false;
      unawaited(
        EmberPortalGateway.closePortalWeb(_sessionTag).catchError((_) {}),
      );
    }
  }
}

/// Manages a compiled [dfwEvalLibrary] EVC program and its scoped host bindings.
final class KernelSandboxSession {
  KernelSandboxSession._(this._vm, this._snapshot, this._binder);

  factory KernelSandboxSession.mount(
    List<int> evcBytes,
    Map<String, String> snapshot, {
    void Function(String)? sink,
  }) {
    sink?.call('[sandbox] Parsing EVC program');
    final program = Program.read(Uint8List.fromList(evcBytes).buffer);
    final exported = program.typedProgram.exports.any(
      (item) => item.library == dfwEvalLibrary && item.name == dfwEvalEntry,
    );
    if (!exported) {
      sink?.call('[sandbox] Entrypoint $dfwEvalLibrary::$dfwEvalEntry missing');
      throw const FormatException('Missing ember kernel EVC entrypoint');
    }
    final vm = Runtime.ofProgram(program)..grant(NetworkPermission.any);
    final cacheDir = snapshot['cacheDir'];
    if (cacheDir != null && cacheDir.isNotEmpty && Directory(cacheDir).isAbsolute) {
      vm.grant(FilesystemPermission.directory(cacheDir));
      sink?.call('[sandbox] Granted cacheDir filesystem permission');
    }
    vm.addTypeAutowrapper(
      (val) => val is Future ? $Future.wrap(val, runtime: vm) : null,
    );
    vm.initialize();
    return KernelSandboxSession._(
      vm,
      Map<String, String>.unmodifiable(snapshot),
      HostCapabilityBinder(vm, sink: sink),
    );
  }

  final Runtime _vm;
  final Map<String, String> _snapshot;
  final HostCapabilityBinder _binder;
  Future<void>? _execution;
  Completer<void>? _timeoutSignal;
  bool _destroyed = false;

  bool get hasMessageSink => _binder.isRoutingWebMessages;

  Future<void> run({Duration limit = const Duration(seconds: 15)}) {
    if (_destroyed) {
      return Future<void>.error(StateError('KernelSandboxSession destroyed'));
    }
    return _execution ??= _runBounded(limit);
  }

  Future<void> _runBounded(Duration limit) async {
    final signal = _timeoutSignal = Completer<void>();
    final deadline = SandboxDeadline(
      initialBudget: limit,
      sink: _binder.sink,
      onTimeout: () {
        if (!signal.isCompleted) {
          _binder.sink?.call('[sandbox] Execution deadline exceeded');
          signal.completeError(TimeoutException('Ember kernel run', limit));
        }
      },
    );
    _binder.onTrackingPauseChanged = (paused) {
      if (paused) {
        deadline.suspend();
      } else {
        deadline.startOrResume();
      }
    };
    deadline.startOrResume();
    try {
      await Future.any<void>(<Future<void>>[
        signal.future,
        _executeKernelEntry(),
      ]);
    } catch (_) {
      _binder.shutdown();
      rethrow;
    } finally {
      deadline.dispose();
      if (!signal.isCompleted) signal.complete();
      _binder.onTrackingPauseChanged = null;
      _timeoutSignal = null;
    }
  }

  Future<void> _executeKernelEntry() async {
    await _vm.executeLib(
      dfwEvalLibrary,
      dfwEvalEntry,
      arguments: <String, Object>{
        'api': _binder.buildApiMap(),
        'snapshot': _snapshot,
      },
    );
  }

  Future<void> destroy() async {
    if (_destroyed) return;
    _destroyed = true;
    final signal = _timeoutSignal;
    if (signal != null && !signal.isCompleted) {
      signal.completeError(StateError('KernelSandboxSession destroyed'));
    }
    _binder.shutdown();
  }
}
