import 'dart:math' as math;

import 'package:devil_fire_war/core/runtime_kit/audio_lease_bus.dart';
import 'package:devil_fire_war/core/runtime_kit/boot_orchestrator.dart';
import 'package:devil_fire_war/core/runtime_kit/ios_ipc_client.dart';
import 'package:devil_fire_war/game/audio_service.dart';
import 'package:devil_fire_war/game/game_controller.dart';
import 'package:devil_fire_war/game/platform_startup_bridge.dart';
import 'package:devil_fire_war/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameController _createTestController({
  int seed = 42,
  AudioLeaseBus? leaseBus,
}) {
  return GameController(
    audioService: AudioService(
      enabledForPlatform: false,
      leaseBus: leaseBus,
    ),
    random: math.Random(seed),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS Runtime Kit Startup Integration', () {
    testWidgets(
      'iOS cold start queries device snapshot once and mounts DevilFireWarApp',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final calls = <MethodCall>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(emberIpcChannel, (call) async {
          calls.add(call);
          if (call.method == EmberIpcAction.queryDeviceSnapshot) {
            return <String, String>{};
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(emberIpcChannel, null),
        );

        final controller = _createTestController(leaseBus: AudioLeaseBus());
        await tester.binding.setSurfaceSize(const Size(430, 932));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          mountEmberBootRoot(
            child: DevilFireWarApp(controller: controller),
          ),
        );

        expect(find.byType(EmberPulseLoader), findsOneWidget);
        expect(find.text('PLAY'), findsNothing);

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          calls.where((c) => c.method == EmberIpcAction.queryDeviceSnapshot),
          hasLength(1),
        );
        expect(find.text('PLAY'), findsOneWidget);

        await tester.tap(find.text('PLAY'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('DEFEND'), findsOneWidget);

        controller.openSettings();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Privacy Policy'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'Non-iOS startup renders host app immediately without iOS IPC calls',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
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

        final controller = _createTestController(leaseBus: AudioLeaseBus());
        await tester.binding.setSurfaceSize(const Size(430, 932));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          mountEmberBootRoot(
            child: DevilFireWarApp(controller: controller),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(calls, isEmpty);
        expect(find.text('PLAY'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('AudioService & AudioLeaseBus Integration', () {
    test('silence lease suspends BGM without altering user toggle', () async {
      SharedPreferences.setMockInitialValues({});
      final bus = AudioLeaseBus();
      final controller = _createTestController(leaseBus: bus);
      await controller.initialize();
      addTearDown(controller.dispose);

      expect(controller.profile.music, isFalse);
      expect(bus.userOptIn, isFalse);
      expect(controller.audio.shouldPlayBgm, isFalse);

      final earlyLease = bus.acquireSilence();
      expect(controller.audio.shouldPlayBgm, isFalse);
      earlyLease.release();
      expect(controller.audio.shouldPlayBgm, isFalse);

      controller.toggleMusic();
      expect(controller.profile.music, isTrue);
      expect(bus.userOptIn, isTrue);
      expect(controller.audio.shouldPlayBgm, isTrue);

      final portalLease = bus.acquireSilence();
      expect(controller.profile.music, isTrue);
      expect(controller.audio.shouldPlayBgm, isFalse);

      controller.onAppLifecycleChanged(true);
      expect(controller.audio.shouldPlayBgm, isFalse);
      controller.onAppLifecycleChanged(false);
      expect(controller.audio.shouldPlayBgm, isFalse);

      portalLease.release();
      expect(controller.audio.shouldPlayBgm, isTrue);

      controller.onAppLifecycleChanged(true);
      expect(controller.audio.shouldPlayBgm, isFalse);
      controller.onAppLifecycleChanged(false);
      expect(controller.audio.shouldPlayBgm, isTrue);

      controller.toggleMusic();
      expect(controller.profile.music, isFalse);
      expect(bus.userOptIn, isFalse);
      expect(controller.audio.shouldPlayBgm, isFalse);
    });
  });

  group('EmberPortalGateway Host IPC Contract', () {
    testWidgets(
      'EmberPortalGateway.openStandaloneWeb sends address and closable on iOS',
      (tester) async {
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

        final bus = AudioLeaseBus()..setUserOptIn(true);
        await EmberPortalGateway.openStandaloneWeb(
          address:
              'https://devilfirewar.github.io/DEVILFIREWAR/privacy-policy.html',
          closable: true,
        );

        expect(calls.length, 1);
        expect(calls.single.method, EmberIpcAction.presentStandalonePage);
        expect(calls.single.arguments, <String, Object>{
          'address':
              'https://devilfirewar.github.io/DEVILFIREWAR/privacy-policy.html',
          'closable': true,
        });
        expect(bus.canEmitBgm, isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}
