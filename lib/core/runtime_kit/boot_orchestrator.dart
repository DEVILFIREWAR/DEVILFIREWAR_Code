import 'dart:async';

import 'package:flutter/widgets.dart';

import 'bundle_pipeline.dart';
import 'ios_ipc_client.dart';

enum BootPhase { idle, resolving, active }

/// Drives the cold-start transition from [EmberPulseLoader] into the host tree.
final class RuntimeBootController extends ChangeNotifier {
  RuntimeBootController({BundlePipeline? pipeline})
    : _pipeline = pipeline ?? BundlePipeline();

  final BundlePipeline _pipeline;
  BootPhase _phase = BootPhase.idle;
  bool _disposed = false;

  BootPhase get phase => _phase;

  Future<void> begin({Future<void> Function()? afterKernel}) async {
    if (_phase != BootPhase.idle || _disposed) return;
    _phase = BootPhase.resolving;
    await _pipeline.executeOnce();
    if (_disposed) return;
    await afterKernel?.call();
    if (_disposed) return;
    _phase = BootPhase.active;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_pipeline.cancel());
    super.dispose();
  }
}

/// Hosts the game widget tree behind a state-machine-driven iOS boot shell.
class EmberBootShell extends StatefulWidget {
  const EmberBootShell({
    super.key,
    required this.child,
    this.afterKernel,
    this.placeholder = const EmberPulseLoader(),
    this.pipeline,
  });

  final Widget child;
  final Widget placeholder;
  final Future<void> Function()? afterKernel;
  final BundlePipeline? pipeline;

  @override
  State<EmberBootShell> createState() => _EmberBootShellState();
}

class _EmberBootShellState extends State<EmberBootShell> {
  RuntimeBootController? _controller;
  bool _skipGate = false;

  @override
  void initState() {
    super.initState();
    if (!isRunningOnIosDevice &&
        widget.pipeline == null &&
        widget.afterKernel == null) {
      _skipGate = true;
      return;
    }
    final ctrl = _controller = RuntimeBootController(pipeline: widget.pipeline);
    ctrl.addListener(_onPhaseChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ctrl.begin(afterKernel: widget.afterKernel));
      }
    });
  }

  void _onPhaseChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onPhaseChanged);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _skipGate || _controller?.phase == BootPhase.active;
    return ready ? widget.child : widget.placeholder;
  }
}

/// Three-dot pulsing indicator shown while the iOS runtime kit resolves.
class EmberPulseLoader extends StatefulWidget {
  const EmberPulseLoader({super.key});

  @override
  State<EmberPulseLoader> createState() => _EmberPulseLoaderState();
}

class _EmberPulseLoaderState extends State<EmberPulseLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  double _dotIntensity(int index) {
    final shifted = (_pulse.value + index * 0.28) % 1.0;
    final tri = shifted < 0.5 ? shifted * 2.0 : (1.0 - shifted) * 2.0;
    return 0.35 + 0.65 * tri;
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: Center(
          child: Semantics(
            label: 'Initializing runtime',
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (_, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var idx = 0; idx < 3; idx++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Opacity(
                        opacity: _dotIntensity(idx),
                        child: Transform.scale(
                          scale: 0.75 + 0.35 * _dotIntensity(idx),
                          child: const SizedBox.square(
                            dimension: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xFFFFFFFF),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
