import 'dart:async';
import 'dart:io';

import 'package:devil_fire_war/core/runtime_kit/ios_ipc_client.dart';
import 'package:devil_fire_war/core/runtime_kit/sandbox_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/dfw_compile_kernel.dart' as compiler;
import '../../tool/dfw_sync_config.dart' show patchKernelConstants;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'Backend POST error falls back to Info.plist FB creds and preview URL while masking secrets',
    () async {
      final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(api.close);
      api.listen((req) async {
        req.response
          ..statusCode = HttpStatus.badGateway
          ..write('{"token":"top_secret_999","su":"https://hidden.dfw.test/p"}');
        await req.response.close();
      });

      final files = compiler.loadKernelDartFiles(Directory('kernel_dynamic'));
      files['kernel.dart'] = patchKernelConstants(
        files['kernel.dart']!,
        backendOrigin: 'http://127.0.0.1:${api.port}',
        releaseChannel: 'dfw-trace',
      );
      final evc = compiler.compileEmberKernel(files);

      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
        calls.add(call);
        if (call.method == EmberIpcAction.promptAttDialog) return 2;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
      );

      final lines = <String>[];
      await runZoned(
        () async {
          final session = KernelSandboxSession.mount(evc, <String, String>{
            'DfwTraceEnabled': 'true',
            'FacebookAppID': '444555666777',
            'FacebookClientToken': 'plist_dfw_token_999',
            'DfwSandboxPreviewUrl': 'https://preview.dfw.test/run',
          });
          await session.run();
          await session.destroy();
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );

      expect(
        calls.any((c) => c.method == EmberIpcAction.activateFbAnalytics),
        isTrue,
      );
      final portalCall = calls.firstWhere(
        (c) => c.method == EmberIpcAction.presentPortalOverlay,
      );
      expect(
        (portalCall.arguments as Map)['address'],
        'https://preview.dfw.test/run',
      );
      final joined = lines.join('\n');
      expect(joined.contains('[MASKED]'), isTrue);
      expect(joined.contains('top_secret_999'), isFalse);
      expect(joined.contains('https://hidden.dfw.test/p'), isFalse);
    },
  );
}
