import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:devil_fire_war/core/runtime_kit/bundle_pipeline.dart';
import 'package:devil_fire_war/core/runtime_kit/ios_ipc_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/dfw_compile_kernel.dart' as compiler;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('Scheduled retries recover on 3rd attempt with valid signed EVC', () async {
    final kp = await Ed25519().newKeyPair();
    final pubB64 = base64Encode((await kp.extractPublicKey()).bytes);
    final evc = compiler.compileEmberKernel(
      compiler.loadKernelDartFiles(Directory('kernel_minimal')),
    );
    final signed = await compiler.attachEd25519Tail(evc, kp);

    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(srv.close);
    var hits = 0;
    srv.listen((req) async {
      hits++;
      if (hits < 3) {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
        return;
      }
      req.response
        ..statusCode = HttpStatus.ok
        ..add(signed);
      await req.response.close();
    });

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      if (call.method == EmberIpcAction.queryDeviceSnapshot) {
        return <String, String>{
          'DfwBundleUri': 'http://127.0.0.1:${srv.port}/bundle.evc',
        };
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    final pipeline = BundlePipeline(customKeyBase64: pubB64);
    addTearDown(pipeline.cancel);
    final status = await pipeline.executeOnce();

    expect(hits, 3);
    expect(status, KernelLoadStatus.loaded);
  });

  test('Rejects unsigned, wrong-key, and corrupted HTTP bundles without retry', () async {
    final kp = await Ed25519().newKeyPair();
    final rogueKp = await Ed25519().newKeyPair();
    final pubB64 = base64Encode((await kp.extractPublicKey()).bytes);
    final evc = compiler.compileEmberKernel(
      compiler.loadKernelDartFiles(Directory('kernel_minimal')),
    );
    final rogueSigned = await compiler.attachEd25519Tail(evc, rogueKp);
    final flipped = List<int>.from(await compiler.attachEd25519Tail(evc, kp));
    flipped[0] ^= 0xaa;

    final fixtures = <String, List<int>>{
      '/raw': evc,
      '/rogue': rogueSigned,
      '/flipped': flipped,
    };
    final seen = <String, int>{};

    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(srv.close);
    srv.listen((req) async {
      seen[req.uri.path] = (seen[req.uri.path] ?? 0) + 1;
      req.response
        ..statusCode = HttpStatus.ok
        ..add(fixtures[req.uri.path]!);
      await req.response.close();
    });

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    for (final path in fixtures.keys) {
      messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
        if (call.method == EmberIpcAction.queryDeviceSnapshot) {
          return <String, String>{
            'DfwBundleUri': 'http://127.0.0.1:${srv.port}$path',
          };
        }
        return null;
      });
      final pipeline = BundlePipeline(customKeyBase64: pubB64);
      addTearDown(pipeline.cancel);
      expect(await pipeline.executeOnce(), KernelLoadStatus.integrityError);
      expect(seen[path], 1);
    }
  });

  test('Aborts oversized responses over 4 MiB on the first attempt', () async {
    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(srv.close);
    var calls = 0;
    srv.listen((req) async {
      calls++;
      req.response.statusCode = HttpStatus.ok;
      final block = List<int>.filled(1024 * 1024, 7);
      for (var i = 0; i < 5; i++) {
        req.response.add(block);
      }
      await req.response.close();
    });

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
      if (call.method == EmberIpcAction.queryDeviceSnapshot) {
        return <String, String>{
          'DfwBundleUri': 'http://127.0.0.1:${srv.port}/big',
        };
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
    );

    final pipeline = BundlePipeline();
    addTearDown(pipeline.cancel);
    expect(await pipeline.executeOnce(), KernelLoadStatus.networkError);
    expect(calls, 1);
  });
}
