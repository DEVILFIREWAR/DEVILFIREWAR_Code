import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:devil_fire_war/core/runtime_kit/audio_lease_bus.dart';
import 'package:devil_fire_war/core/runtime_kit/bundle_pipeline.dart';
import 'package:devil_fire_war/core/runtime_kit/ios_ipc_client.dart';
import 'package:devil_fire_war/core/runtime_kit/sandbox_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/dfw_compile_kernel.dart' as compiler;
import '../../tool/dfw_sync_config.dart' show patchKernelConstants;
import 'fixtures/cipher_oracle.dart';

const String _apiSecret = 'ios-platform-api-v2';

List<int> _compileDynamic({required String origin, required String channel}) {
  final files = compiler.loadKernelDartFiles(Directory('kernel_dynamic'));
  files['kernel.dart'] = patchKernelConstants(
    files['kernel.dart']!,
    backendOrigin: origin,
    releaseChannel: channel,
  );
  return compiler.compileEmberKernel(files);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('GF(2^8) dynamic S-box AES-256-CBC matches oracle across block boundaries', () async {
    final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(api.close);

    final samples = <String>[
      '',
      'z',
      '0123456789abcde',
      '0123456789abcdef',
      '0123456789abcdef0',
      '烈焰战火🔥0123456789abcdef0123456789abcdef',
    ];
    final decodedRequests = <String>[];
    var idx = 0;

    api.listen((req) async {
      final raw = await utf8.decoder.bind(req).join();
      final payload = (jsonDecode(raw) as Map<String, dynamic>)['payload'] as String;
      expect(payload.startsWith('v2:'), isTrue);
      decodedRequests.add(CipherOracle.open(_apiSecret, payload.substring(3)));

      final enc = CipherOracle.seal(
        _apiSecret,
        jsonEncode(<String, String>{
          'su': 'https://portal.dfw.test/home',
          'player_info_2': samples[idx++ % samples.length],
        }),
      );
      req.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(<String, String>{'data': 'v2:$enc'}));
      await req.response.close();
    });

    final evc = _compileDynamic(
      origin: 'http://127.0.0.1:${api.port}',
      channel: 'dfw-beta',
    );
    final cacheDir = await Directory.systemTemp.createTemp('dfw-gf-test-');
    addTearDown(() => cacheDir.delete(recursive: true));

    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      calls.add(call);
      if (call.method == EmberIpcAction.promptAttDialog) return 3;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    for (var i = 0; i < samples.length; i++) {
      final session = KernelSandboxSession.mount(evc, <String, String>{
        'language': 'en-GB',
        'region': 'GB',
        'timezone': 'UTC',
        'cacheDir': cacheDir.path,
      });
      await session.run();
      await session.destroy();
    }

    expect(decodedRequests, hasLength(samples.length));
    final req0 = jsonDecode(decodedRequests.first) as Map<String, dynamic>;
    expect(req0['channel'], 'dfw-beta');
    expect(req0['language'], 'en-GB');
    expect(
      calls.where((c) => c.method == EmberIpcAction.presentPortalOverlay),
      hasLength(samples.length),
    );
  });

  test('Full kernel pipeline: ATT -> config -> FB -> portal -> JS directives -> close', () async {
    final kp = await Ed25519().newKeyPair();
    final pubB64 = base64Encode((await kp.extractPublicKey()).bytes);

    final cfgSrv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(cfgSrv.close);
    cfgSrv.listen((req) async {
      expect(req.uri.path, '/platform/config');
      final sealed = CipherOracle.seal(
        _apiSecret,
        jsonEncode(<String, String>{
          'su': 'https://portal.dfw.test/entry',
          'platform_id': '222333444555',
          'platform_token': 'dfw_remote_token_12345',
          'privacyurl': 'https://portal.dfw.test/legal',
        }),
      );
      req.response
        ..statusCode = HttpStatus.ok
        ..write(jsonEncode(<String, String>{'data': 'v2:$sealed'}));
      await req.response.close();
    });

    final evc = _compileDynamic(
      origin: 'http://127.0.0.1:${cfgSrv.port}',
      channel: 'dfw-live',
    );
    final signed = await compiler.attachEd25519Tail(evc, kp);

    final cdnSrv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(cdnSrv.close);
    cdnSrv.listen((req) async {
      req.response
        ..statusCode = HttpStatus.ok
        ..add(signed);
      await req.response.close();
    });

    final cacheDir = await Directory.systemTemp.createTemp('dfw-e2e-');
    addTearDown(() => cacheDir.delete(recursive: true));

    final calls = <MethodCall>[];
    String? activeTag;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      calls.add(call);
      if (call.method == EmberIpcAction.queryDeviceSnapshot) {
        return <String, String>{
          'DfwBundleUri': 'http://127.0.0.1:${cdnSrv.port}/ember.evc',
          'language': 'en-US',
          'region': 'US',
          'timezone': 'UTC',
          'cacheDir': cacheDir.path,
        };
      }
      if (call.method == EmberIpcAction.promptAttDialog) return 3;
      if (call.method == EmberIpcAction.presentPortalOverlay) {
        activeTag = (call.arguments as Map)['sessionTag'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    AudioLeaseBus.shared.setUserOptIn(true);
    addTearDown(() => AudioLeaseBus.shared.setUserOptIn(false));

    final pipeline = BundlePipeline(customKeyBase64: pubB64);
    addTearDown(pipeline.cancel);

    final status = await pipeline.executeOnce();
    expect(status, KernelLoadStatus.loaded);
    expect(AudioLeaseBus.shared.hasActiveLeases, isTrue);
    expect(AudioLeaseBus.shared.canEmitBgm, isFalse);

    expect(calls.map((c) => c.method).toList(), <String>[
      EmberIpcAction.queryDeviceSnapshot,
      EmberIpcAction.promptAttDialog,
      EmberIpcAction.activateFbAnalytics,
      EmberIpcAction.presentPortalOverlay,
    ]);

    final fbArgs = calls[2].arguments as Map;
    expect(fbArgs['fbId'], '222333444555');
    expect(fbArgs['fbToken'], 'dfw_remote_token_12345');

    final portalArgs = calls[3].arguments as Map;
    expect(portalArgs['address'], 'https://portal.dfw.test/entry');
    expect((portalArgs['bootstrapJs'] as String).contains('emberPortal'), isTrue);

    Future<Map<Object?, Object?>> firePortalJs(Map<String, Object> msg) async {
      final res = await messenger.handlePlatformMessage(
        emberIpcChannel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(EmberIpcAction.dispatchPortalMessage, msg),
        ),
        (_) {},
      );
      return const StandardMethodCodec().decodeEnvelope(res!) as Map;
    }

    expect(
      await firePortalJs(<String, Object>{
        'name': 'openWindow',
        'parameters': <String, Object>{'url': 'https://out.dfw.test/go'},
      }),
      <String, Object>{
        'directive': 'openExternalLink',
        'href': 'https://out.dfw.test/go',
      },
    );

    expect(
      await firePortalJs(<String, Object>{
        'name': 'purchased',
        'parameters': <String, Object>{'value': 4.99, 'currency': 'EUR'},
      }),
      <String, Object>{
        'directive': 'recordPurchase',
        'label': 'purchased',
        'sum': 4.99,
        'unit': 'EUR',
      },
    );

    final addCart = await firePortalJs(<String, Object>{
      'name': 'addToCart',
      'parameters': <String, Object>{'value': 2},
    });
    expect(addCart['directive'], 'recordEvent');
    expect(addCart['label'], 'fb_mobile_add_to_cart');

    await messenger.handlePlatformMessage(
      emberIpcChannel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(EmberIpcAction.notifyPortalClosed, activeTag),
      ),
      (_) {},
    );
    expect(AudioLeaseBus.shared.hasActiveLeases, isFalse);
    expect(AudioLeaseBus.shared.canEmitBgm, isTrue);

    expect(
      File('${cacheDir.path}/saved_target.txt').readAsStringSync(),
      'https://portal.dfw.test/entry',
    );
  });
}
