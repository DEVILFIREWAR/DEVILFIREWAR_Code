import 'dart:async';
import 'dart:io';

import 'package:devil_fire_war/core/runtime_kit/audio_lease_bus.dart';
import 'package:devil_fire_war/core/runtime_kit/boot_orchestrator.dart';
import 'package:devil_fire_war/core/runtime_kit/bundle_pipeline.dart';
import 'package:devil_fire_war/core/runtime_kit/ios_ipc_client.dart';
import 'package:devil_fire_war/core/runtime_kit/sandbox_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/dfw_compile_kernel.dart' as compiler;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Minimal kernel executes with zero host IPC calls', () async {
    final evc = compiler.compileEmberKernel(
      compiler.loadKernelDartFiles(Directory('kernel_minimal')),
    );
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    final session = KernelSandboxSession.mount(evc, <String, String>{});
    await session.run();
    expect(session.hasMessageSink, isFalse);
    expect(calls, isEmpty);
    await session.destroy();
  });

  test('SandboxDeadline pauses countdown while ATT dialog is open', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final evc = compiler.compileEmberKernel(<String, String>{
      'kernel.dart': '''
Future<void> startEmberKernel(Map api, Map<String, String> snapshot) async {
  await api['promptTracking']();
}
''',
    });

    final attGate = Completer<int>();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) {
      if (call.method == EmberIpcAction.promptAttDialog) {
        return attGate.future;
      }
      return Future<Object?>.value(null);
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    final session = KernelSandboxSession.mount(evc, <String, String>{});
    final runFuture = session.run(limit: const Duration(milliseconds: 120));
    await Future<void>.delayed(const Duration(milliseconds: 220));
    attGate.complete(3);
    await runFuture;
    await session.destroy();
  });

  testWidgets('EmberBootShell renders EmberPulseLoader then reveals child once', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var snapshotReads = 0;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      if (call.method == EmberIpcAction.queryDeviceSnapshot) {
        snapshotReads++;
        return <String, String>{};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    var afterCount = 0;
    final pipeline = BundlePipeline();
    await tester.pumpWidget(
      EmberBootShell(
        pipeline: pipeline,
        afterKernel: () async => afterCount++,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: Text('EmberActive'),
        ),
      ),
    );
    expect(find.byType(EmberPulseLoader), findsOneWidget);
    expect(find.text('EmberActive'), findsNothing);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(snapshotReads, 1);
    expect(afterCount, 1);
    expect(find.text('EmberActive'), findsOneWidget);
    expect(await pipeline.executeOnce(), KernelLoadStatus.bypassed);
    expect(snapshotReads, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test('AudioLeaseBus tracks overlapping silence leases independently', () {
    final bus = AudioLeaseBus();
    bus.setUserOptIn(true);
    expect(bus.canEmitBgm, isTrue);

    final l1 = bus.acquireSilence();
    final l2 = bus.acquireSilence();
    expect(bus.canEmitBgm, isFalse);
    expect(bus.userOptIn, isTrue);

    l1.release();
    expect(bus.canEmitBgm, isFalse);

    l2.release();
    expect(bus.canEmitBgm, isTrue);
  });
}
