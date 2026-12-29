import 'dart:math' as math;
import 'package:devil_fire_war/game/audio_service.dart';
import 'package:devil_fire_war/game/game_constants.dart';
import 'package:devil_fire_war/game/game_controller.dart';
import 'package:devil_fire_war/main.dart';
import 'package:devil_fire_war/ui/screens/battle_screen.dart';
import 'package:devil_fire_war/ui/screens/lobby_screen.dart';
import 'package:devil_fire_war/ui/screens/start_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameController _createTestController({int seed = 42}) {
  return GameController(
    audioService: AudioService(enabledForPlatform: false),
    random: math.Random(seed),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Core Formulas & Balance (Spec Sections 5 & 6)', () {
    test('Weapon damage, fire interval, and tier formulas match spec exactly', () {
      expect(GameConstants.weaponDamage(1), 10);
      expect(GameConstants.weaponDamage(2), 13);
      expect(GameConstants.weaponDamage(3), 18);
      expect(GameConstants.weaponDamage(5), 31);
      expect(GameConstants.weaponDamage(10), 130);
      expect(GameConstants.weaponDamage(20), 2255);

      expect(GameConstants.weaponInterval(1), closeTo(0.83, 1e-6));
      expect(GameConstants.weaponInterval(2), closeTo(0.72, 1e-6));
      expect(GameConstants.weaponInterval(3), closeTo(0.61, 1e-6));
      expect(GameConstants.weaponInterval(4), closeTo(0.94, 1e-6));

      // T5 consecutive 6 purchases = 34 + 40 + 45 + 50 + 55 + 60 = 284
      final prices = List.generate(6, (n) => GameConstants.weaponBuyPrice(5, n));
      expect(prices, [34, 40, 45, 50, 55, 60]);
      expect(prices.reduce((a, b) => a + b), 284);

      // Forge strikes cap at 8 (QA04)
      expect(GameConstants.forgeStrikes(1), 4);
      expect(GameConstants.forgeStrikes(3), 6);
      expect(GameConstants.forgeStrikes(5), 8);
      expect(GameConstants.forgeStrikes(18), 8);
    });

    test('Nickname sanitization falls back to Ember (QA02)', () {
      expect(GameConstants.sanitizeNickname('   !!!###   '), 'Ember');
      expect(GameConstants.sanitizeNickname('  Blaze 99  '), 'Blaze 99');
      expect(GameConstants.sanitizeNickname('TooLongNickname123'), 'TooLongNic');
    });

    test('Wave modes, eras, and benchmark tiers match Wave Table (6.3)', () {
      expect(GameConstants.waveMode(1), WaveMode.normal);
      expect(GameConstants.waveMode(3), WaveMode.elite);
      expect(GameConstants.waveMode(5), WaveMode.crystalRift);
      expect(GameConstants.waveMode(9), WaveMode.bombRift);
      expect(GameConstants.waveMode(10), WaveMode.boss);
      expect(GameConstants.eraTitle(1), 'Ash Age');
      expect(GameConstants.eraTitle(50), 'Inferno Age');
      expect(GameConstants.eraTitle(51), 'Endless');
      expect(GameConstants.benchmarkTier(1), 1);
      expect(GameConstants.benchmarkTier(5), 2);
      expect(GameConstants.benchmarkTier(10), 4);
      expect(GameConstants.benchmarkTier(50), 18);
      expect(GameConstants.waveBaseReward(1), 42);
      expect(GameConstants.waveBaseReward(10), 60);
    });
  });

  group('Gameplay State Machine & Economy', () {
    test('Tutorial 4-step flow creates T2 Hatchet at 120 coins (QA06)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.enterLobbyFromStart();
      c.startBattle();

      expect(c.tutorialStep, 1);
      expect(c.profile.gold, 120);

      // Step 1: tap forge 4 times
      for (int i = 0; i < 4; i++) {
        c.tapForge();
      }
      expect(c.profile.slots[5], 1);
      expect(c.profile.gold, 120);
      expect(c.tutorialStep, 2);

      // Step 2: move slot 5 -> lane 3 (slot 2)
      c.moveOrMergeSlot(5, 2);
      expect(c.profile.slots[2], 1);
      expect(c.profile.slots[5], 0);
      expect(c.tutorialStep, 3);

      // Step 3: tap forge 4 times
      for (int i = 0; i < 4; i++) {
        c.tapForge();
      }
      expect(c.profile.slots[5], 1);
      expect(c.tutorialStep, 4);

      // Step 4: merge onto lane 3 -> T2 Hatchet & tutorial complete
      c.moveOrMergeSlot(5, 2);
      expect(c.profile.slots[2], 2);
      expect(c.profile.slots[5], 0);
      expect(c.tutorialStep, 0);
      expect(c.profile.tutorialPending, isFalse);
      expect(c.profile.gold, 120);
    });

    test('T20 + T20 swaps without producing T21 or swallowing (QA05)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.tutorialPending = false;
      c.profile.slots[0] = 20;
      c.profile.slots[5] = 20;
      c.startBattle();

      c.moveOrMergeSlot(5, 0);
      expect(c.profile.slots[0], 20);
      expect(c.profile.slots[5], 20);
      expect(c.currentOfferTier, 20);
      expect(c.currentForgeTier, 18);
      expect(c.currentForgeStrikes, 8);
    });

    test('Sandbox trial never mutates real save (QA03)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.gold = 250;
      c.profile.wave = 4;
      c.profile.slots[2] = 3;
      c.goHome();

      c.startTrial(wave: 10);
      expect(c.isTrial, isTrue);
      expect(c.profile.gold, 3000);
      expect(c.profile.wave, 10);
      c.pay(-500, 'Trial Spend');
      expect(c.profile.gold, 2500);

      c.goHome();
      expect(c.isTrial, isFalse);
      expect(c.profile.gold, 250);
      expect(c.profile.wave, 4);
      expect(c.profile.slots[2], 3);
    });

    test('Crystal Rift loans weapons up to benchmark B and restores real slots (QA11)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.tutorialPending = false;
      c.profile.wave = 5; // Crystal Rift, B = 2
      c.profile.slots = List<int>.filled(14, 0);
      c.profile.slots[2] = 1;

      c.startBattle();
      expect(c.battle!.mode, WaveMode.crystalRift);
      for (int i = 0; i < 5; i++) {
        expect(c.profile.slots[i], 2);
      }
      // Offer tier ignores loaned weapons
      expect(c.currentOfferTier, 3);

      c.goHome();
      expect(c.profile.slots[2], 1);
      expect(c.profile.slots[0], 0);
    });

    test('Bomb fuse expiry destroys weapon & 9 stored bombs trigger Forge Overload -35% (QA12)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.tutorialPending = false;
      c.profile.wave = 10; // Boss wave
      c.profile.wallLevel = 1; // maxHP = 100
      c.profile.slots[2] = 5;

      c.startBattle();
      final b = c.battle!;
      // Spawn the boss
      c.stepFrame(0.05);
      expect(b.enemies.length, 1);

      // Put bomb in storage slot 5, move to gold slot 2 -> armed with 5s fuse
      b.bombLoad[5] = 1.0;
      c.moveOrMergeSlot(5, 2);
      expect(b.bombLoad[5], 0.0);
      expect(b.bombLoad[2], 5.0);

      // Let fuse expire (>5s)
      for (int i = 0; i < 110; i++) {
        c.stepFrame(0.05);
      }
      expect(b.bombLoad[2], 0.0);
      expect(c.profile.slots[2], 0); // Weapon in slot 2 destroyed

      // Fill all 9 storage cells with landed bombs -> Forge Overload (-35 HP from 100 = 65)
      b.hp = 100.0;
      c.profile.slots[6] = 4; // underlying storage weapon must survive overload
      for (int i = 5; i < 14; i++) {
        b.bombLoad[i] = 1.0;
      }
      c.stepFrame(0.05);
      expect(b.hp, 65.0);
      expect(b.storedBombCount, 0);
      expect(c.profile.slots[6], 4);
    });

    test('Treasure Hunt has 24 unmarked chests (8 per key), Master Key 5 uses, and single-credit integrity (QA14/QA20)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.tutorialPending = false;
      c.profile.wave = 10;
      c.startBattle();
      c.enterVault();

      final v = c.battle!.vault!;
      expect(v.chests.length, 24);
      expect(v.chests.where((x) => x.keyType == 0).length, 8);
      expect(v.chests.where((x) => x.keyType == 1).length, 8);
      expect(v.chests.where((x) => x.keyType == 2).length, 8);
      // Age 0 (Ash) total of all 24 chests = sum(10+2i, i=0..23) = 792
      final sumAll = v.chests.fold<int>(0, (s, x) => s + x.value);
      expect(sumAll, 792);

      final startGold = c.profile.gold;
      // Claim ad-free Master Key (5 uses)
      c.claimFreeVaultMasterKeys();
      expect(c.profile.masterKeys, 5);
      expect(v.chosenKey, 3);

      // Open chest 0 using Master Key
      final c0 = v.chests.first;
      c.tapVaultField(c0.x, c0.y);
      expect(c0.opened, isTrue);
      expect(c.profile.masterKeys, 4);
      expect(c.profile.gold, startGold + c0.value);

      // Re-tapping opened chest does NOT deduct master key or pay twice
      c.tapVaultField(c0.x, c0.y);
      expect(c.profile.masterKeys, 4);
      expect(c.profile.gold, startGold + c0.value);
    });

    test('Wave 50 Victory advances into Wave 51 Endless preserving wallet and gear (QA21)', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _createTestController();
      await c.initialize();
      c.profile.tutorialPending = false;
      c.profile.wave = 50;
      c.profile.gold = 900;
      c.profile.wallLevel = 5;
      c.profile.slots[2] = 19;

      c.startBattle();
      c.enterVault();
      c.battle!.vault!.done = true;
      c.pendingWaveReward = GameConstants.waveBaseReward(50);
      c.claimWaveReward();

      expect(c.profile.wave, 51);
      expect(c.currentEraTitle, 'Endless');
      expect(c.profile.wallLevel, 5);
      expect(c.profile.slots[2], 19);
      expect(c.profile.gold, 900 + 140);
    });
    test('Privacy Policy remote URL and bundled local HTML fallback asset are configured', () async {
      expect(
        GameConstants.remotePrivacyUrl,
        'https://devilfirewar.github.io/DEVILFIREWAR/privacy-policy.html',
      );
      final localHtml = await rootBundle.loadString(GameConstants.localPrivacyAsset);
      expect(localHtml, contains('Devil Fire War'));
      expect(localHtml, contains('Privacy Policy'));
      expect(localHtml, contains('support@devilfirewar.com'));
    });
  });

  group('Widget Rendering & UI Flows', () {
    testWidgets('Start -> Lobby -> Settings (with Privacy Policy) -> Battle renders cleanly without ads', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = _createTestController();
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(DevilFireWarApp(controller: controller));
      await tester.pump(const Duration(milliseconds: 100));

      // Start screen shows PLAY and zero AD badges
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.textContaining('AD'), findsNothing);

      // Enter Lobby
      await tester.tap(find.text('PLAY'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('DEFEND'), findsOneWidget);
      expect(find.text('Ash Age'), findsOneWidget);

      // Open Settings and confirm Privacy Policy button exists
      controller.openSettings();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      controller.closeModal();
      await tester.pump(const Duration(milliseconds: 100));

      // Enter Battle (Tutorial Step 1)
      await tester.tap(find.text('DEFEND'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Tap Forge four times'), findsOneWidget);
      expect(find.text('Forge T1'), findsOneWidget);

      // Verify Vault screen renders cleanly with zero overflows
      controller.startTrial(wave: 10, openVaultDirectly: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('TREASURE HUNT'), findsOneWidget);
      expect(find.text('Ruby'), findsOneWidget);
      expect(find.text('Frost'), findsOneWidget);
      expect(find.text('Jade'), findsOneWidget);
      expect(find.textContaining('AD'), findsNothing);

      // Verify Lobby modals render cleanly with zero overflows
      controller.goHome();
      await tester.pump(const Duration(milliseconds: 100));
      for (final open in [
        controller.openDaily,
        controller.openWheel,
        controller.openShop,
        () => controller.openCollection(tab: 0),
        controller.openTrials,
        controller.openHelp,
        controller.openProfile,
        controller.openRecords,
      ]) {
        open();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.textContaining('AD'), findsNothing);
        controller.closeModal();
        await tester.pump(const Duration(milliseconds: 100));
      }
    });

    testWidgets('Full-screen edge-to-edge adaptation across mobile & tablet sizes without side black bars', (tester) async {
      final devices = <({String name, Size size, FakeViewPadding padding})>[
        (
          name: 'iPhone SE (16:9)',
          size: const Size(375, 667),
          padding: const FakeViewPadding(top: 20),
        ),
        (
          name: 'iPhone 15 (19.5:9 + Dynamic Island)',
          size: const Size(393, 852),
          padding: const FakeViewPadding(top: 59, bottom: 34),
        ),
        (
          name: 'iPhone 15 Pro Max (430x932 + Insets)',
          size: const Size(430, 932),
          padding: const FakeViewPadding(top: 59, bottom: 34),
        ),
        (
          name: 'Android Tall (21:9)',
          size: const Size(360, 840),
          padding: const FakeViewPadding(top: 32, bottom: 16),
        ),
        (
          name: 'iPad Portrait (3:4)',
          size: const Size(768, 1024),
          padding: const FakeViewPadding(top: 24, bottom: 20),
        ),
      ];

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
        tester.view.resetViewPadding();
      });

      for (final dev in devices) {
        SharedPreferences.setMockInitialValues({});
        final controller = _createTestController();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = dev.size;
        tester.view.padding = dev.padding;
        tester.view.viewPadding = dev.padding;

        await tester.pumpWidget(DevilFireWarApp(controller: controller));
        await tester.pump(const Duration(milliseconds: 100));

        // 1. StartScreen covers full viewport edge-to-edge (no black bars)
        final startRect = tester.getRect(find.byType(StartScreen));
        expect(startRect.left, closeTo(0.0, 0.5), reason: '${dev.name} Start left');
        expect(startRect.top, closeTo(0.0, 0.5), reason: '${dev.name} Start top');
        expect(startRect.width, closeTo(dev.size.width, 0.5), reason: '${dev.name} Start width');
        expect(startRect.height, closeTo(dev.size.height, 0.5), reason: '${dev.name} Start height');

        // 2. LobbyScreen covers full viewport edge-to-edge
        controller.enterLobbyFromStart();
        await tester.pump(const Duration(milliseconds: 100));
        final lobbyRect = tester.getRect(find.byType(LobbyScreen));
        expect(lobbyRect.left, closeTo(0.0, 0.5), reason: '${dev.name} Lobby left');
        expect(lobbyRect.width, closeTo(dev.size.width, 0.5), reason: '${dev.name} Lobby width');
        expect(lobbyRect.height, closeTo(dev.size.height, 0.5), reason: '${dev.name} Lobby height');

        // 3. BattleScreen covers full viewport edge-to-edge
        controller.startBattle();
        await tester.pump(const Duration(milliseconds: 100));
        final battleRect = tester.getRect(find.byType(BattleScreen));
        expect(battleRect.left, closeTo(0.0, 0.5), reason: '${dev.name} Battle left');
        expect(battleRect.width, closeTo(dev.size.width, 0.5), reason: '${dev.name} Battle width');
        expect(battleRect.height, closeTo(dev.size.height, 0.5), reason: '${dev.name} Battle height');

        // 4. Vault screen renders cleanly & touch coordinates align on every size
        controller.startTrial(wave: 10, openVaultDirectly: true);
        await tester.pump(const Duration(milliseconds: 100));
        final vaultRect = tester.getRect(find.byType(BattleScreen));
        expect(vaultRect.width, closeTo(dev.size.width, 0.5), reason: '${dev.name} Vault width');
        expect(vaultRect.height, closeTo(dev.size.height, 0.5), reason: '${dev.name} Vault height');

        // 5. Modal renders cleanly within safe viewport without overflow
        controller.goHome();
        controller.openWheel();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Rift Wheel'), findsOneWidget);
        controller.closeModal();
        await tester.pump(const Duration(milliseconds: 100));

        // Cleanly unmount before next device
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
