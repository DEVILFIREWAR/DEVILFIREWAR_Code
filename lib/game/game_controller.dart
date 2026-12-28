import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_service.dart';
import 'battle_models.dart';
import 'game_constants.dart';
import 'player_profile.dart';

enum AppScreen { start, lobby, battle, vault }

enum ModalKind {
  none,
  profile,
  records,
  settings,
  help,
  daily,
  wheel,
  wheelClaim,
  shop,
  collection,
  cardDetail,
  trials,
  riftIntro,
  paused,
  sellConfirm,
  useItem,
  leaveCoins,
  waveClear,
  ordinaryChest,
  victory,
  defeat,
}

class GameController extends ChangeNotifier {
  static const String _saveKey = 'dfw_save_v1';

  final AudioService audio;
  final math.Random _rng;
  SharedPreferences? _prefs;

  PlayerProfile profile = PlayerProfile();
  PlayerProfile? _realProfileBackup;
  BattleState? battle;

  AppScreen screen = AppScreen.start;
  ModalKind activeModal = ModalKind.none;
  bool modalDismissible = true;

  // Auxiliary modal payloads
  int collectionTab = 0; // 0: Arms, 1: Demons, 2: Bosses
  int detailCardIndex = 0;
  int pendingSellSlot = -1;
  int pendingUseItemIndex = 0; // 0: Repair, 1: Power
  int pendingWaveReward = 0;
  bool wheelSpinning = false;
  int wheelTargetIndex = 0;
  double wheelAngleTurns = 0.0;
  bool lastVictoryWasBoss = false;

  // Battle interaction state
  int tutorialStep = 0; // 0 = inactive, 1..4 = active steps
  int selectedSlot = -1;

  // Toast message
  String? toastMessage;
  Timer? _toastTimer;
  Timer? _vaultEndTimer;
  Timer? _wheelTimer;
  int _flyingCoinCounter = 0;

  bool _storageWarningShown = false;
  bool _isBackgrounded = false;

  GameController({
    AudioService? audioService,
    math.Random? random,
  })  : audio = audioService ?? AudioService(),
        _rng = random ?? math.Random();

  bool get isTrial => _realProfileBackup != null;
  bool get hasModal => activeModal != ModalKind.none;

  List<int> get realSlots => battle?.heldRealSlots ?? profile.slots;
  int get currentOfferTier => GameConstants.offerTier(realSlots);
  int get currentForgeTier => GameConstants.forgeTier(realSlots);
  int get currentForgeStrikes => GameConstants.forgeStrikes(currentForgeTier);
  int get currentOrdersThisWave =>
      profile.orderWave == profile.wave ? profile.orders : 0;
  int get currentBuyPrice =>
      GameConstants.weaponBuyPrice(currentOfferTier, currentOrdersThisWave);
  int get currentMaxWallHp => GameConstants.maxWallHp(profile.wallLevel);
  int get currentWallUpgradeCost =>
      GameConstants.wallUpgradeCost(profile.wallLevel);
  int get currentAgeIndex => GameConstants.ageIndex(profile.wave);
  String get currentEraTitle => GameConstants.eraTitle(profile.wave);
  WaveMode get currentWaveMode => GameConstants.waveMode(profile.wave);

  int get nowMs => DateTime.now().millisecondsSinceEpoch;

  int get wheelFreeCooldownRemainingSec {
    final diff = profile.nextFreeSpinMs - nowMs;
    return diff > 0 ? (diff / 1000.0).ceil() : 0;
  }

  int get freeSupplyCooldownRemainingSec {
    final diff = profile.freeSupplyReadyMs - nowMs;
    return diff > 0 ? (diff / 1000.0).ceil() : 0;
  }

  bool get dailyClaimedToday =>
      profile.lastDailyDate == GameConstants.dateKey(DateTime.now());

  Future<void> initialize({SharedPreferences? prefs}) async {
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
      final raw = _prefs?.getString(_saveKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          profile = PlayerProfile.fromJson(decoded);
        }
      }
    } catch (_) {
      if (!_storageWarningShown) {
        _storageWarningShown = true;
        showToast('Storage unavailable • session only');
      }
    }

    await audio.init(
      sound: profile.sound,
      music: profile.music,
      haptic: profile.haptic,
    );
    notifyListeners();
  }

  void saveProfile() {
    if (isTrial) return;
    if (_prefs == null) return;
    try {
      final data = profile.toJson(overrideSlots: battle?.heldRealSlots);
      _prefs!.setString(_saveKey, jsonEncode(data));
    } catch (_) {
      if (!_storageWarningShown) {
        _storageWarningShown = true;
        showToast('Storage unavailable • session only');
      }
    }
  }

  void showToast(String message) {
    toastMessage = message;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 1750), () {
      toastMessage = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void onAppLifecycleChanged(bool paused) {
    _isBackgrounded = paused;
    if (paused) {
      audio.onAppPaused();
      if (screen == AppScreen.battle &&
          battle != null &&
          !battle!.closed &&
          !hasModal) {
        openPause();
      }
    } else {
      audio.onAppResumed();
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation & Modals
  // ---------------------------------------------------------------------------

  void enterLobbyFromStart() {
    audio.playSfx(GameSfx.click);
    audio.hapticLight();
    goHome();
  }

  void goHome() {
    _restoreLoanSlots();
    if (_realProfileBackup != null) {
      profile = _realProfileBackup!;
      _realProfileBackup = null;
    }
    _vaultEndTimer?.cancel();
    _wheelTimer?.cancel();
    wheelSpinning = false;
    battle = null;
    tutorialStep = 0;
    selectedSlot = -1;
    activeModal = ModalKind.none;
    modalDismissible = true;
    screen = AppScreen.lobby;
    saveProfile();
    notifyListeners();
  }

  void openModal(ModalKind kind, {bool dismissible = true}) {
    if (wheelSpinning) return;
    audio.playSfx(GameSfx.click, volume: 0.45);
    activeModal = kind;
    modalDismissible = dismissible;
    notifyListeners();
  }

  void closeModal() {
    if (!modalDismissible || wheelSpinning) return;
    activeModal = ModalKind.none;
    saveProfile();
    notifyListeners();
  }

  void _forceCloseModal() {
    activeModal = ModalKind.none;
    modalDismissible = true;
    saveProfile();
    notifyListeners();
  }

  void openProfile() => openModal(ModalKind.profile);
  void openRecords() => openModal(ModalKind.records);
  void openSettings() => openModal(ModalKind.settings);
  void openHelp() => openModal(ModalKind.help);
  void openDaily() => openModal(ModalKind.daily);
  void openShop() => openModal(ModalKind.shop);
  void openTrials() => openModal(ModalKind.trials);
  void openPause() => openModal(ModalKind.paused);

  void openCollection({int tab = 0}) {
    collectionTab = tab.clamp(0, 2);
    openModal(ModalKind.collection);
  }

  void openCardDetail(int cardIndex, int tab) {
    collectionTab = tab.clamp(0, 2);
    detailCardIndex = cardIndex;
    openModal(ModalKind.cardDetail);
  }

  void openWheel() {
    if (profile.pendingWheelIndex != null) {
      openModal(ModalKind.wheelClaim, dismissible: _canDeferPendingWheel());
    } else {
      openModal(ModalKind.wheel);
    }
  }

  bool _canDeferPendingWheel() {
    final idx = profile.pendingWheelIndex;
    if (idx == null) return true;
    final prizeVal = GameConstants.wheelPrizes[idx];
    return prizeVal <= -2 && (profile.tutorialPending || !hasStorageSpace);
  }

  // ---------------------------------------------------------------------------
  // Profile, Settings, Ledger
  // ---------------------------------------------------------------------------

  void updateProfileInfo({required String rawName, required int avatar}) {
    profile.name = GameConstants.sanitizeNickname(rawName);
    if (GameConstants.profileAvatars.contains(avatar)) {
      profile.avatar = avatar;
    }
    audio.playSfx(GameSfx.click);
    saveProfile();
    _forceCloseModal();
    showToast('Profile saved');
  }

  void selectAvatar(int avatar) {
    if (GameConstants.profileAvatars.contains(avatar)) {
      profile.avatar = avatar;
      audio.playSfx(GameSfx.click);
      saveProfile();
      notifyListeners();
    }
  }

  void toggleMusic() {
    profile.music = !profile.music;
    audio.updatePreferences(
      sound: profile.sound,
      music: profile.music,
      haptic: profile.haptic,
    );
    saveProfile();
    notifyListeners();
  }

  void toggleSound() {
    profile.sound = !profile.sound;
    audio.updatePreferences(
      sound: profile.sound,
      music: profile.music,
      haptic: profile.haptic,
    );
    if (profile.sound) audio.playSfx(GameSfx.click);
    saveProfile();
    notifyListeners();
  }

  void toggleHaptic() {
    profile.haptic = !profile.haptic;
    audio.updatePreferences(
      sound: profile.sound,
      music: profile.music,
      haptic: profile.haptic,
    );
    if (profile.haptic) audio.hapticLight();
    saveProfile();
    notifyListeners();
  }

  bool pay(int delta, String reason, {bool silentToast = false}) {
    if (profile.gold + delta < 0) {
      if (!silentToast) {
        audio.playSfx(GameSfx.error);
        showToast('Not enough coins');
      }
      return false;
    }
    profile.gold += delta;
    profile.logs.insert(
      0,
      CoinLogEntry(
        reason: reason,
        delta: delta,
        balanceAfter: profile.gold,
      ),
    );
    if (profile.logs.length > GameConstants.maxCoinLogs) {
      profile.logs.removeRange(GameConstants.maxCoinLogs, profile.logs.length);
    }
    saveProfile();
    return true;
  }

  void _discoverCard(int artIndex, {bool notifyUnlock = false}) {
    if (artIndex < 0 || artIndex >= GameConstants.cardNames.length) return;
    if (!profile.seen.contains(artIndex)) {
      profile.seen.add(artIndex);
      if (notifyUnlock) {
        showToast('Unlocked · ${GameConstants.cardNames[artIndex]}');
        audio.playSfx(GameSfx.merge, volume: 0.5);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Daily Reward, Shop, Rift Wheel (100% Ad-Free)
  // ---------------------------------------------------------------------------

  void claimDailyReward() {
    if (dailyClaimedToday) return;
    final dayIdx = profile.dailyDays % 7;
    final amount = (dayIdx + 1) * 50;
    profile.lastDailyDate = GameConstants.dateKey(DateTime.now());
    profile.dailyDays++;
    pay(amount, 'Daily');
    audio.playSfx(GameSfx.victory);
    audio.hapticMerge();
    _forceCloseModal();
    showToast('Daily reward +$amount coins');
  }

  void buyShopItem(int itemIndex) {
    // 0: Repair (40), 1: Power (80)
    final cost = itemIndex == 0 ? 40 : 80;
    final reason = itemIndex == 0 ? 'Shop Repair' : 'Shop Power';
    if (!pay(-cost, reason)) return;
    if (itemIndex == 0) {
      profile.healCount++;
    } else {
      profile.powerCount++;
    }
    audio.playSfx(GameSfx.coin);
    audio.hapticLight();
    saveProfile();
    notifyListeners();
    showToast(itemIndex == 0 ? 'Repair Potion added' : 'Power Surge added');
  }

  void claimFreeSupplyWeapon() {
    if (profile.tutorialPending || tutorialStep > 0) {
      showToast('Finish the tutorial first');
      return;
    }
    if (!hasStorageSpace) {
      showToast('Storage full or sealed');
      return;
    }
    final cd = freeSupplyCooldownRemainingSec;
    if (cd > 0) {
      showToast('Ready in ${cd}s');
      return;
    }
    if (buyWeapon(free: true)) {
      profile.freeSupplyReadyMs =
          nowMs + GameConstants.freeSupplyCooldownSec * 1000;
      saveProfile();
      notifyListeners();
      showToast('Supply T$currentForgeTier added to storage');
    }
  }

  int wheelTierForSlice(int sliceIndex) {
    if (profile.pendingWheelIndex == sliceIndex &&
        profile.pendingWheelTier > 0) {
      return profile.pendingWheelTier;
    }
    final prize = GameConstants.wheelPrizes[sliceIndex];
    if (prize == -2) return currentOfferTier;
    return math.min(GameConstants.maxWeaponTier, currentOfferTier + 1);
  }

  String wheelPrizeLabel(int sliceIndex) {
    final prize = GameConstants.wheelPrizes[sliceIndex];
    if (prize <= -2) {
      final t = wheelTierForSlice(sliceIndex);
      return 'T$t ${GameConstants.cardNames[t - 1]}';
    }
    if (prize == 0) return 'Power';
    if (prize == -1) return 'Repair';
    return '$prize coins';
  }

  int wheelPrizeArtIndex(int sliceIndex) {
    final prize = GameConstants.wheelPrizes[sliceIndex];
    if (prize <= -2) return wheelTierForSlice(sliceIndex) - 1;
    if (prize > 0) return 58; // coin pile
    return prize == -1 ? 57 : 56; // 57 repair, 56 power
  }

  void spinWheel({bool paidBonus = false}) {
    if (wheelSpinning || profile.pendingWheelIndex != null) return;
    if (!paidBonus) {
      if (wheelFreeCooldownRemainingSec > 0) return;
      profile.nextFreeSpinMs = nowMs + GameConstants.wheelCooldownSec * 1000;
    } else {
      if (!pay(-60, 'Wheel Spin')) return;
    }

    final idx = _rng.nextInt(GameConstants.wheelPrizes.length);
    profile.pendingWheelIndex = idx;
    profile.pendingWheelTier =
        GameConstants.wheelPrizes[idx] <= -2 ? wheelTierForSlice(idx) : 0;
    saveProfile();

    wheelSpinning = true;
    modalDismissible = false;
    wheelTargetIndex = idx;
    // Spin 5 full revolutions plus exact landing offset so slice `idx` aligns under top pointer
    final currentFrac = wheelAngleTurns % 1.0;
    final targetFrac = (1.0 - idx / 8.0) % 1.0;
    double deltaFrac = targetFrac - currentFrac;
    if (deltaFrac <= 0) deltaFrac += 1.0;
    wheelAngleTurns += 5.0 + deltaFrac;

    audio.playSfx(GameSfx.bombThrow);
    audio.hapticLight();
    notifyListeners();

    _wheelTimer?.cancel();
    _wheelTimer = Timer(const Duration(milliseconds: 2700), () {
      wheelSpinning = false;
      activeModal = ModalKind.wheelClaim;
      modalDismissible = _canDeferPendingWheel();
      audio.playSfx(GameSfx.victory);
      audio.hapticMerge();
      notifyListeners();
    });
  }

  void collectPendingWheelReward() {
    final idx = profile.pendingWheelIndex;
    if (idx == null) return;
    final prize = GameConstants.wheelPrizes[idx];
    final tier = wheelTierForSlice(idx);

    if (prize <= -2) {
      if (!hasStorageSpace || profile.tutorialPending || tutorialStep > 0) {
        activeModal = ModalKind.wheelClaim;
        modalDismissible = true;
        notifyListeners();
        return;
      }
      final slot = firstVacantStorageSlot();
      profile.slots[slot] = tier;
      _discoverCard(tier - 1);
    }

    profile.pendingWheelIndex = null;
    profile.pendingWheelTier = 0;

    if (prize > 0) {
      pay(prize, 'Wheel');
      audio.playSfx(GameSfx.coin);
    } else if (prize > -2) {
      if (prize == -1) {
        profile.healCount++;
      } else {
        profile.powerCount++;
      }
      audio.playSfx(GameSfx.coin);
    } else {
      audio.playSfx(GameSfx.merge);
    }

    saveProfile();
    _forceCloseModal();
    showToast(
      prize <= -2
          ? 'T$tier ${GameConstants.cardNames[tier - 1]} added'
          : 'Reward collected',
    );
  }

  // ---------------------------------------------------------------------------
  // Battle Setup & Trials
  // ---------------------------------------------------------------------------

  void startBattle() {
    _vaultEndTimer?.cancel();
    selectedSlot = -1;
    activeModal = ModalKind.none;
    modalDismissible = true;
    screen = AppScreen.battle;

    tutorialStep = profile.tutorialPending ? 1 : 0;
    if (tutorialStep > 0) {
      profile.slots = List<int>.filled(GameConstants.totalSlots, 0);
      profile.gold = math.max(120, profile.gold);
    }

    if (profile.orderWave != profile.wave) {
      profile.orderWave = profile.wave;
      profile.orders = 0;
    }

    final mode = currentWaveMode;
    final totalTargets = GameConstants.enemyCountForWave(profile.wave, mode);
    final limit = mode == WaveMode.bombRift
        ? GameConstants.bombRiftSeconds
        : GameConstants.crystalRiftSeconds;

    final b = BattleState(
      mode: mode,
      hp: currentMaxWallHp.toDouble(),
      totalTargets: totalTargets,
      timeLimit: limit,
    );
    battle = b;

    if (mode == WaveMode.crystalRift) {
      b.heldRealSlots = List<int>.from(profile.slots);
      final bench = GameConstants.benchmarkTier(profile.wave);
      for (int i = 0; i < 5; i++) {
        if (profile.slots[i] < bench) {
          profile.slots[i] = bench;
        }
      }
    }

    if (b.isRift) {
      activeModal = ModalKind.riftIntro;
      modalDismissible = false;
    }

    audio.playSfx(GameSfx.click);
    saveProfile();
    notifyListeners();
  }

  void dismissRiftIntro() {
    if (activeModal == ModalKind.riftIntro) {
      audio.playSfx(GameSfx.click);
      _forceCloseModal();
    }
  }

  void startTrial({
    required int wave,
    int presetWeaponTier = 0,
    bool practiceTutorial = false,
    int? forcedEnemyId,
    bool openVaultDirectly = false,
    bool triggerDefeatDirectly = false,
  }) {
    _realProfileBackup ??= profile.clone();
    profile = _realProfileBackup!.clone();
    profile.wave = wave.clamp(1, 999);
    profile.gold = 3000;
    profile.tutorialPending = practiceTutorial;
    profile.slots = List<int>.filled(GameConstants.totalSlots, 0);

    if (!practiceTutorial) {
      final bench = GameConstants.benchmarkTier(profile.wave);
      profile.slots[2] =
          presetWeaponTier > 0 ? presetWeaponTier : math.min(20, bench + 2);
      if (forcedEnemyId == null) {
        for (int i = 0; i < 5; i++) {
          if (profile.slots[i] == 0) {
            profile.slots[i] = bench;
          }
        }
      }
    }

    startBattle();
    if (forcedEnemyId != null && forcedEnemyId >= 20 && battle != null) {
      battle!.forcedEnemyId = forcedEnemyId;
    }
    if (openVaultDirectly && battle != null) {
      battle!.closed = true;
      enterVault();
    } else if (triggerDefeatDirectly && battle != null) {
      _triggerDefeat();
    }
  }

  void _restoreLoanSlots() {
    if (battle?.heldRealSlots != null) {
      profile.slots = List<int>.from(battle!.heldRealSlots!);
      battle!.heldRealSlots = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Forge, Buy, Sell, Upgrade, Items, Auto-fit, Slots, Bombs
  // ---------------------------------------------------------------------------

  int firstVacantStorageSlot() {
    final b = battle;
    for (int i = 5; i < GameConstants.totalSlots; i++) {
      final occupiedByBomb = b?.hasBomb(i) ?? false;
      if (profile.slots[i] == 0 && !occupiedByBomb) return i;
    }
    return -1;
  }

  bool get hasStorageSpace =>
      !(battle?.isRift ?? false) && firstVacantStorageSlot() >= 5;

  void tapForge() {
    final b = battle;
    if (b == null || b.isRift || b.sweeping || hasModal) return;
    if (tutorialStep == 2 || tutorialStep == 4) {
      showToast('Drag the glowing blade to lane 3');
      return;
    }
    selectedSlot = -1;
    if (!hasStorageSpace) {
      audio.playSfx(GameSfx.error);
      showToast('Storage full · merge or deploy');
      return;
    }

    final targetSlot = firstVacantStorageSlot();
    final tier = currentForgeTier;
    b.lastForgeStrikeTime = b.time;
    b.forgeTaps++;
    audio.playSfx(GameSfx.forge);
    audio.hapticLight();

    if (b.forgeTaps >= currentForgeStrikes) {
      b.forgeTaps = 0;
      profile.slots[targetSlot] = tier;
      b.slotMergeBounce[targetSlot] = 1.0;
      if (tutorialStep == 1 || tutorialStep == 3) {
        tutorialStep++;
      }
      _discoverCard(tier - 1);
      audio.playSfx(GameSfx.merge, volume: 0.65);
      audio.hapticMerge();
      saveProfile();
    }
    notifyListeners();
  }

  bool buyWeapon({bool free = false}) {
    if (tutorialStep > 0) {
      showToast('Finish the tutorial first');
      return false;
    }
    if (!hasStorageSpace) {
      audio.playSfx(GameSfx.error);
      showToast('Storage full or sealed');
      return false;
    }
    final slot = firstVacantStorageSlot();
    final tier = free ? currentForgeTier : currentOfferTier;
    final cost = currentBuyPrice;
    if (!free && !pay(-cost, 'Buy T$tier')) {
      return false;
    }
    profile.slots[slot] = tier;
    if (!free) {
      profile.orders = currentOrdersThisWave + 1;
      profile.orderWave = profile.wave;
    }
    if (battle != null) {
      battle!.slotMergeBounce[slot] = 1.0;
    }
    _discoverCard(tier - 1, notifyUnlock: true);
    audio.playSfx(GameSfx.coin);
    audio.hapticLight();
    saveProfile();
    notifyListeners();
    return true;
  }

  void buyWeaponFromShop() {
    if (buyWeapon(free: false)) {
      showToast('Weapon added to storage');
    }
  }

  void skipTutorial() {
    profile.tutorialPending = false;
    tutorialStep = 0;
    if (battle != null) {
      battle!.forgeTaps = 0;
    }
    if (profile.slots[2] < 2) {
      profile.slots[2] = 2;
      _discoverCard(1);
    }
    audio.playSfx(GameSfx.click);
    saveProfile();
    notifyListeners();
  }

  void upgradeWall() {
    final b = battle;
    if (b == null || tutorialStep > 0 || b.sweeping || hasModal) return;
    final cost = currentWallUpgradeCost;
    if (!pay(-cost, 'Wall')) return;
    profile.wallLevel++;
    b.hp += 40.0;
    audio.playSfx(GameSfx.merge);
    audio.hapticMerge();
    saveProfile();
    notifyListeners();
  }

  void autoFitWeapons() {
    final b = battle;
    if (b == null || b.isRift || b.isBoss || tutorialStep > 0 || b.sweeping) {
      return;
    }
    selectedSlot = -1;
    bool moved = false;
    for (final lane in const [2, 0, 4, 1, 3]) {
      if (profile.slots[lane] != 0) continue;
      int bestSlot = -1;
      int bestTier = 0;
      for (int s = 5; s < GameConstants.totalSlots; s++) {
        if (profile.slots[s] > bestTier && !b.hasBomb(s)) {
          bestTier = profile.slots[s];
          bestSlot = s;
        }
      }
      if (bestSlot < 0) break;
      profile.slots[lane] = bestTier;
      profile.slots[bestSlot] = 0;
      b.slotMergeBounce[lane] = 0.8;
      moved = true;
    }
    if (moved) {
      audio.playSfx(GameSfx.click);
      audio.hapticLight();
      saveProfile();
      notifyListeners();
    }
  }

  void promptSellSelected() {
    final b = battle;
    if (b == null ||
        selectedSlot < 0 ||
        tutorialStep > 0 ||
        b.isRift ||
        b.sweeping ||
        b.hasBomb(selectedSlot) ||
        profile.slots[selectedSlot] == 0) {
      showToast('Select a weapon first');
      return;
    }
    pendingSellSlot = selectedSlot;
    openModal(ModalKind.sellConfirm);
  }

  void confirmSellWeapon() {
    final idx = pendingSellSlot;
    if (idx < 0 || idx >= GameConstants.totalSlots) {
      _forceCloseModal();
      return;
    }
    final tier = profile.slots[idx];
    if (tier <= 0) {
      _forceCloseModal();
      return;
    }
    final value = GameConstants.weaponSellValue(tier);
    profile.slots[idx] = 0;
    selectedSlot = -1;
    pendingSellSlot = -1;
    pay(value, 'Sale');
    audio.playSfx(GameSfx.coin);
    audio.hapticLight();
    _forceCloseModal();
  }

  void promptUseBattleItem(int itemIndex) {
    final b = battle;
    if (b == null || tutorialStep > 0 || b.sweeping) return;
    if (itemIndex == 0 && b.hp >= currentMaxWallHp) {
      showToast('Wall is full');
      return;
    }
    if (itemIndex == 1 && b.powerRemaining > 0) {
      showToast('Power active');
      return;
    }
    pendingUseItemIndex = itemIndex;
    openModal(ModalKind.useItem);
  }

  void activateBattleItem({required bool useStock}) {
    final b = battle;
    if (b == null) return;
    final isPower = pendingUseItemIndex == 1;
    if (useStock) {
      if (isPower) {
        if (profile.powerCount <= 0) return;
        profile.powerCount--;
      } else {
        if (profile.healCount <= 0) return;
        profile.healCount--;
      }
    } else {
      final cost = isPower ? 80 : 40;
      if (!pay(-cost, isPower ? 'Power Boost' : 'Wall Repair')) return;
    }

    if (isPower) {
      b.powerRemaining = 30.0;
      showToast('Double damage for 30s!');
    } else {
      final healAmount = currentMaxWallHp * 0.30;
      b.hp = math.min(currentMaxWallHp.toDouble(), b.hp + healAmount);
      showToast('Wall repaired +30%');
    }
    audio.playSfx(GameSfx.merge);
    audio.hapticMerge();
    saveProfile();
    _forceCloseModal();
  }

  void handleSlotTap(int index) {
    final b = battle;
    if (b == null || b.sweeping || hasModal) return;
    if (b.isRift && !b.isBombRift) return; // Crystal Rift sealed

    if (b.isRaid &&
        (b.isBombRift ||
            b.hasBomb(index) ||
            (selectedSlot >= 5 && b.hasBomb(selectedSlot)))) {
      if (index < 5 && b.hasBomb(index)) {
        lobBomb(index);
        return;
      }
      if (selectedSlot >= 5 && b.hasBomb(selectedSlot) && index < 5) {
        _handleBombMove(selectedSlot, index);
        return;
      }
      if (index >= 5 && b.hasBomb(index)) {
        selectedSlot = selectedSlot == index ? -1 : index;
        audio.playSfx(GameSfx.click, volume: 0.4);
        notifyListeners();
        return;
      }
      if (b.isBombRift) return;
    }

    if (selectedSlot >= 0 && selectedSlot != index) {
      moveOrMergeSlot(selectedSlot, index);
    } else {
      if (profile.slots[index] == 0) {
        selectedSlot = -1;
      } else {
        selectedSlot = selectedSlot == index ? -1 : index;
        audio.playSfx(GameSfx.click, volume: 0.4);
      }
      notifyListeners();
    }
  }

  void handleSlotDrop(int from, int to) {
    final b = battle;
    if (b == null || b.sweeping || hasModal) return;
    if (from == to) {
      handleSlotTap(from);
      return;
    }
    moveOrMergeSlot(from, to);
  }

  void moveOrMergeSlot(int from, int to) {
    final b = battle;
    if (b == null || from == to || from < 0 || to < 0) return;

    if (b.isRaid && (b.isBombRift || b.hasBomb(from) || b.hasBomb(to))) {
      _handleBombMove(from, to);
      return;
    }
    if (b.isRift || profile.slots[from] == 0) return;

    if (tutorialStep > 0) {
      final allowed =
          (tutorialStep == 2 || tutorialStep == 4) && from == 5 && to == 2;
      if (!allowed) {
        showToast('Follow the glowing slots');
        return;
      }
    }

    final fromTier = profile.slots[from];
    final toTier = profile.slots[to];
    final isMerge = fromTier == toTier && fromTier < GameConstants.maxWeaponTier;

    if (isMerge) {
      profile.slots[from] = 0;
      profile.slots[to] = toTier + 1;
      b.slotMergeBounce[to] = 1.0;
      _discoverCard(toTier, notifyUnlock: true);
      audio.playSfx(GameSfx.merge);
      audio.hapticMerge();
    } else {
      profile.slots[from] = toTier;
      profile.slots[to] = fromTier;
      b.slotMergeBounce[to] = 0.65;
      audio.playSfx(GameSfx.click);
      audio.hapticLight();
    }

    if (tutorialStep > 0) {
      tutorialStep++;
      if (tutorialStep >= 5) {
        tutorialStep = 0;
        profile.tutorialPending = false;
        showToast('Guard all five lanes!');
      }
    }

    selectedSlot = -1;
    saveProfile();
    notifyListeners();
  }

  void _handleBombMove(int from, int to) {
    final b = battle;
    if (b == null) return;
    if (from == to && from < 5 && b.hasBomb(from)) {
      lobBomb(from);
      return;
    }
    if (from >= 5 && b.hasBomb(from) && to < 5) {
      if (b.hasBomb(to)) {
        audio.playSfx(GameSfx.error);
        showToast('Slot armed · tap to fire');
        return;
      }
      b.bombLoad[from] = 0.0;
      b.bombLoad[to] = 5.0; // 5-second fuse, manual fire required
      selectedSlot = -1;
      audio.playSfx(GameSfx.click);
      audio.hapticLight();
      notifyListeners();
      return;
    }
    if (from == to && from >= 5 && b.hasBomb(from)) {
      selectedSlot = selectedSlot == from ? -1 : from;
      notifyListeners();
    }
  }

  void lobBomb(int slotIndex) {
    final b = battle;
    if (b == null ||
        !b.hasBomb(slotIndex) ||
        slotIndex >= 5 ||
        b.enemies.isEmpty ||
        b.enemies.first.hp <= 0) {
      return;
    }
    b.bombLoad[slotIndex] = 0.0;
    selectedSlot = -1;
    b.shots.add(ProjectileEntity(
      isBomb: true,
      lane: slotIndex,
      x: GameConstants.laneX(slotIndex),
      y: 457.0,
    ));
    audio.playSfx(GameSfx.bombThrow);
    audio.hapticLight();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 60 FPS Simulation Tick (Battle + Vault)
  // ---------------------------------------------------------------------------

  void stepFrame(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    if (_isBackgrounded) return;

    if (screen == AppScreen.vault) {
      _tickVault(dt);
      return;
    }
    if (screen != AppScreen.battle) return;
    final b = battle;
    if (b == null || b.closed || hasModal) return;

    // Animate visual decay even during tutorial
    for (int i = 0; i < b.slotMergeBounce.length; i++) {
      if (b.slotMergeBounce[i] > 0) {
        b.slotMergeBounce[i] = math.max(0.0, b.slotMergeBounce[i] - dt * 3.0);
      }
    }
    _tickFlyingCoins(b, dt);
    _tickSlotBursts(b, dt);

    if (tutorialStep > 0) {
      b.time += dt;
      notifyListeners();
      return;
    }

    _tickBattleSimulation(b, dt);
    notifyListeners();
  }

  void _tickFlyingCoins(BattleState b, double dt) {
    b.flyingCoins.removeWhere((c) {
      c.elapsed += dt;
      return c.elapsed >= c.duration;
    });
  }

  void _tickSlotBursts(BattleState b, double dt) {
    b.slotBursts.removeWhere((s) {
      s.elapsed += dt;
      return s.elapsed >= s.duration;
    });
  }

  void _tickBattleSimulation(BattleState b, double dt) {
    b.time += dt;
    b.spawnCooldown -= dt;
    b.powerRemaining = math.max(0.0, b.powerRemaining - dt);
    b.wallShake = math.max(0.0, b.wallShake - dt);

    for (int i = 0; i < 5; i++) {
      if (b.laneRecoil[i] > 0) {
        b.laneRecoil[i] = math.max(0.0, b.laneRecoil[i] - dt * 3.6);
      }
    }

    if (b.remainingSpawns > 0 && b.spawnCooldown <= 0) {
      _spawnNextEnemy(b);
    }

    b.enemies.removeWhere((m) => m.hp <= 0);
    b.dying.removeWhere((m) {
      m.fade -= dt;
      return m.fade <= 0;
    });

    // Check clear -> sweep phase
    if (b.enemies.isEmpty && b.remainingSpawns <= 0) {
      if (b.dying.isEmpty) {
        _tickSweep(b, dt);
      }
      return;
    }

    // Rift timer check
    if (b.isRift && b.time >= b.timeLimit) {
      _triggerDefeat();
      return;
    }

    // Boss & Bomb Rift bomb pitching / fuses
    if (b.isRaid) {
      _tickHazards(b, dt);
      if (b.hp <= 0) {
        _triggerDefeat();
        return;
      }
    }

    // Sparks
    b.sparks.removeWhere((q) {
      q.x += q.vx * dt;
      q.y += q.vy * dt;
      q.vy += 230.0 * dt;
      q.remaining -= dt;
      return q.remaining <= 0;
    });

    // Enemy advance & wall attacks
    for (final m in b.enemies) {
      m.flash = math.max(0.0, m.flash - dt);
      m.attackCooldown -= dt;
      final wallStopY = 427.0 - m.size * 0.28;
      if (!b.isRift) {
        final speed =
            GameConstants.enemySpeedForWave(profile.wave, b.mode, m.id);
        m.y = math.min(wallStopY, m.y + dt * speed);
      }
      m.attacking = !b.isRift && m.y >= wallStopY;
      if (m.attacking && m.attackCooldown <= 0) {
        final dmg = GameConstants.enemyWallDamage(profile.wave, b.mode);
        b.hp = math.max(0.0, b.hp - dmg);
        m.attackCooldown = 1.0;
        b.wallShake = 0.18;
        audio.playSfx(GameSfx.wallHit, volume: 0.65);
        if (b.hp <= 0) {
          _triggerDefeat();
          return;
        }
      }
    }

    // Lane weapons auto-fire strictly within their own lane
    for (int lane = 0; lane < 5; lane++) {
      final tier = profile.slots[lane];
      b.laneCooldowns[lane] -= dt;
      EnemyEntity? target;
      for (final m in b.enemies) {
        if (m.lane == lane && m.hp > 0) {
          if (target == null || m.y > target.y) target = m;
        }
      }
      if (!b.isBombRift &&
          !b.hasBomb(lane) &&
          tier > 0 &&
          target != null &&
          b.laneCooldowns[lane] <= 0) {
        b.laneCooldowns[lane] = GameConstants.weaponInterval(tier);
        b.laneRecoil[lane] = 1.0;
        final dmg =
            GameConstants.weaponDamage(tier) * (b.powerRemaining > 0 ? 2.0 : 1.0);
        b.shots.add(ProjectileEntity(
          isBomb: false,
          lane: lane,
          x: GameConstants.laneX(lane),
          y: 449.0,
          tier: tier,
          damage: dmg,
        ));
      }
    }

    // Projectiles update & collisions
    b.shots.removeWhere((o) {
      if (o.isBomb) {
        o.bombProgress += dt / 0.68;
        if (o.bombProgress >= 1.0) {
          if (b.enemies.isNotEmpty) {
            final enemy = b.enemies.first;
            b.blasts.add(BlastRing(x: enemy.x, y: enemy.y));
            _hitEnemy(b, enemy, enemy.maxHp / 9.0 + 0.0001, 54);
          }
          audio.playSfx(GameSfx.boom, volume: 0.8);
          audio.hapticHeavy();
          return true;
        }
        return false;
      } else {
        o.age += dt;
        final speed =
            (380.0 + o.tier * 7.0) * (1.0 + math.min(0.55, o.age));
        o.y -= dt * speed;
        EnemyEntity? hitTarget;
        for (final m in b.enemies) {
          if (m.lane == o.lane &&
              m.hp > 0 &&
              o.y <= m.y + m.size * 0.32 &&
              o.y >= m.y - m.size * 0.52) {
            if (hitTarget == null || m.y > hitTarget.y) hitTarget = m;
          }
        }
        if (hitTarget != null) {
          _hitEnemy(b, hitTarget, o.damage, o.tier - 1);
          return true;
        }
        return o.y <= 0;
      }
    });

    b.blasts.removeWhere((ring) {
      ring.remaining -= dt;
      return ring.remaining <= 0;
    });
    b.fx.removeWhere((f) {
      f.remaining -= dt;
      return f.remaining <= 0;
    });
  }

  void _spawnNextEnemy(BattleState b) {
    final age = currentAgeIndex;
    final int id;
    if (b.forcedEnemyId != null) {
      id = b.forcedEnemyId!;
    } else if (b.isRift && !b.isBombRift) {
      id = 53; // crystal
    } else if (b.isBoss || b.isBombRift) {
      id = 40 + age;
    } else {
      id = 20 + 4 * age + ((b.remainingSpawns + profile.wave) % 4);
    }

    final hp = GameConstants.enemyHpForWave(profile.wave, b.mode, id);
    final seq = b.totalTargets - b.remainingSpawns;
    int lane;
    if (b.isBoss || b.isBombRift || (b.forcedEnemyId != null && isTrial)) {
      lane = 2;
    } else {
      lane = const [2, 0, 4, 1, 3][seq % 5];
    }

    final isBig = b.isBoss || b.isBombRift;
    final startY = isBig
        ? 118.0
        : b.isRift
            ? 105.0 + (lane % 2) * 92.0
            : 43.0;
    final size = isBig
        ? 149.0
        : b.mode == WaveMode.elite
            ? 78.0
            : 65.0;

    b.enemies.add(EnemyEntity(
      lane: lane,
      id: id,
      x: GameConstants.laneX(lane),
      y: startY,
      hp: hp,
      maxHp: hp,
      size: size,
      phase: seq * 1.6,
    ));

    if (id < 45) {
      _discoverCard(id);
    }

    b.remainingSpawns--;
    b.spawnCooldown = b.isRift
        ? 0.55
        : (seq % 5 == 4
            ? 2.55
            : math.max(0.62, 1.03 - 0.009 * profile.wave));
  }

  void _hitEnemy(BattleState b, EnemyEntity m, double damage, int artIdx) {
    if (m.hp <= 0) return;
    m.hp -= damage;
    _spawnSparks(
      b,
      m.x,
      m.y + 10.0,
      artIdx == 54 ? 0xFFFF5021 : 0xFFFFBF41,
      count: artIdx == 54 ? 24 : 9,
    );
    m.flash = 0.2;
    b.fx.add(FloatingFx(
      x: m.x,
      y: m.y - 15.0,
      text: '−${damage.round()}',
      remaining: 0.67,
    ));

    if (artIdx < 20 && _rng.nextDouble() < GameConstants.stuckWeaponChance) {
      m.stuck.add(StuckWeapon(
        offsetX: _rng.nextDouble() * 34.0 - 17.0,
        artIndex: artIdx,
      ));
      if (m.stuck.length > GameConstants.maxStuckWeapons) {
        m.stuck.removeAt(0);
      }
    }

    if (m.hp <= 0) {
      final dropAmount = b.isBoss ? 60 : (5 + currentAgeIndex);
      profile.kills++;
      _scatterCoins(b, m, dropAmount);
      saveProfile();
      m.fade = 0.44;
      b.dying.add(m);
      audio.playSfx(GameSfx.kill, volume: 0.55);
    } else if (artIdx != 54) {
      audio.playSfx(GameSfx.hit, volume: 0.3);
    }
  }

  void _spawnSparks(
    BattleState b,
    double x,
    double y,
    int colorVal, {
    int count = 10,
  }) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2.0;
      final speed = 30.0 + _rng.nextDouble() * 138.0;
      b.sparks.add(SparkParticle(
        x: x,
        y: y,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 30.0,
        remaining: 0.2 + _rng.nextDouble() * 0.22,
        colorValue: i % 3 == 0 ? 0xFFFFF6B8 : colorVal,
      ));
    }
  }

  void _tickHazards(BattleState b, double dt) {
    if (b.enemies.isEmpty || b.enemies.first.hp <= 0) return;
    final boss = b.enemies.first;

    // Armed gold-slot bomb fuses
    for (int i = 0; i < 5; i++) {
      if (b.hasBomb(i)) {
        b.bombLoad[i] = math.max(0.0, b.bombLoad[i] - dt);
        if (b.bombLoad[i] == 0.0) {
          final lostTier = profile.slots[i];
          profile.slots[i] = 0;
          b.slotBursts.add(SlotBurstAnim(slotIndex: i));
          b.wallShake = 0.28;
          audio.playSfx(GameSfx.boom, volume: 0.85);
          audio.hapticHeavy();
          showToast(
            'Lane ${i + 1} · ${lostTier > 0 ? '${GameConstants.cardNames[lostTier - 1]} destroyed' : 'Bomb exploded'}',
          );
          saveProfile();
        }
      }
    }

    // Boss pitching bombs into vacant storage cells
    b.bossPitchCooldown -= dt;
    if (b.bossPitchCooldown <= 0) {
      const order = [9, 5, 13, 7, 11, 8, 10, 6, 12];
      final candidates = order.where((idx) {
        final alreadyLanded = b.hasBomb(idx);
        final inFlight = b.fallingBombs.any((f) => f.slotIndex == idx);
        return !alreadyLanded && !inFlight;
      }).toList();

      if (candidates.isNotEmpty) {
        final chosen = candidates[b.bossVolley % candidates.length];
        b.bossVolley++;
        final col = (chosen - 5) % 3;
        final row = (chosen - 5) ~/ 3;
        b.fallingBombs.add(FallingBomb(
          slotIndex: chosen,
          startX: boss.x + 31.0,
          startY: boss.y + 62.0,
          destX: 154.0 + col * 61.0,
          destY: 694.0 + row * 61.0,
        ));
        audio.playSfx(GameSfx.bombThrow, volume: 0.55);
      }
      b.bossPitchCooldown = b.isBombRift ? 1.38 : 2.1;
    }

    // Falling bombs landing
    b.fallingBombs.removeWhere((f) {
      f.progress += dt / 0.82;
      if (f.progress >= 1.0) {
        b.bombLoad[f.slotIndex] = 1.0;
        audio.playSfx(GameSfx.wallHit, volume: 0.4);
        return true;
      }
      return false;
    });

    // Forge overload when all 9 storage cells hold landed bombs simultaneously
    if (b.storedBombCount == GameConstants.storageSlots) {
      for (int i = 5; i < GameConstants.totalSlots; i++) {
        b.bombLoad[i] = 0.0;
        b.slotBursts.add(SlotBurstAnim(slotIndex: i));
      }
      selectedSlot = -1;
      final penalty = (currentMaxWallHp * 0.35).ceil();
      b.hp = math.max(0.0, b.hp - penalty);
      b.wallShake = 0.45;
      audio.playSfx(GameSfx.boom, volume: 0.95);
      audio.hapticHeavy();
      showToast('Forge overload · wall −35%');
    }
  }

  // ---------------------------------------------------------------------------
  // Coin Drops, Manual Swipe Pickup, Sweep Phase
  // ---------------------------------------------------------------------------

  void _scatterCoins(BattleState b, EnemyEntity m, int amount) {
    final count = math.min(amount, 24);
    final radius = count > 10 ? 87.0 : 41.0;
    for (int i = 0; i < count; i++) {
      final angle = i * 2.4 + b.time;
      final spread = radius * math.sqrt((i + 1) / count);
      final tx = (m.x + math.cos(angle) * spread).clamp(14.0, 416.0);
      final ty =
          (m.y + math.sin(angle) * spread * 0.68 + 22.0 + _rng.nextDouble() * 30.0)
              .clamp(48.0, 415.0);
      final value = (amount ~/ count) + (i < (amount % count) ? 1 : 0);
      b.drops.add(CoinDrop(
        targetX: tx,
        targetY: ty,
        fromX: m.x,
        fromY: m.y,
        spawnedAt: b.time,
        phase: angle,
        value: value,
      ));
    }
    if (!b.coinTipShown) {
      b.coinTipShown = true;
      showToast('Tap or swipe over coins to collect');
    }
  }

  void grabCoinsAlongSegment(double ax, double ay, double bx, double by) {
    final b = battle;
    if (b == null ||
        screen != AppScreen.battle ||
        tutorialStep > 0 ||
        hasModal ||
        b.closed) {
      return;
    }

    final dx = bx - ax;
    final dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    int pickedSum = 0;
    int spawnedVisuals = 0;

    b.drops.removeWhere((drop) {
      final cx = drop.currentX;
      final cy = drop.currentY;
      final u = lenSq > 0.0001
          ? (((cx - ax) * dx + (cy - ay) * dy) / lenSq).clamp(0.0, 1.0)
          : 0.0;
      final px = ax + dx * u - cx;
      final py = ay + dy * u - cy;
      final dist = math.sqrt(px * px + py * py);
      if (dist > GameConstants.coinPickupRadius) return false;

      pickedSum += drop.value;
      if (spawnedVisuals < 7) {
        spawnedVisuals++;
        _spawnFlyingCoin(b, cx, cy + GameConstants.topBarHeight, spawnedVisuals);
      }
      return true;
    });

    if (pickedSum > 0) {
      b.earnedPickup += pickedSum;
      pay(pickedSum, 'Pickup');
      audio.playSfx(GameSfx.coin, volume: 0.65);
      audio.hapticLight();
      b.fx.add(FloatingFx(
        x: bx.clamp(31.0, 397.0),
        y: math.max(68.0, by),
        text: '+$pickedSum',
        remaining: 0.8,
        isCoin: true,
      ));
      notifyListeners();
    }
  }

  void _spawnFlyingCoin(BattleState b, double x, double y, int idx) {
    b.flyingCoins.add(FlyingCoinAnim(
      id: ++_flyingCoinCounter,
      startX: x,
      startY: y,
      ctrlX: x + (65.0 - x) * 0.35 + math.sin(idx * 3.8) * 38.0,
      ctrlY: y + (31.0 - y) * 0.42 - 28.0,
      duration: 0.42 + idx * 0.02,
    ));
  }

  void _tickSweep(BattleState b, double dt) {
    if (!b.sweeping) {
      b.sweeping = true;
      b.fallingBombs.clear();
      b.bombLoad.fillRange(0, b.bombLoad.length, 0.0);
      b.shots.clear();
      selectedSlot = -1;
      audio.playSfx(GameSfx.victory, volume: 0.6);
    }
    b.fx.removeWhere((f) {
      f.remaining -= dt;
      return f.remaining <= 0;
    });
    b.sparks.clear();

    if (b.drops.isEmpty) {
      b.sweepClearDelay += dt;
      if (b.sweepClearDelay > 0.7) {
        finishWaveSweep();
      }
    }
  }

  void requestEndSweep() {
    final b = battle;
    if (b == null || !b.sweeping || b.closed) return;
    if (b.drops.isNotEmpty) {
      openModal(ModalKind.leaveCoins);
      return;
    }
    finishWaveSweep();
  }

  void confirmLeaveRemainingCoins() {
    _forceCloseModal();
    finishWaveSweep();
  }

  void finishWaveSweep() {
    final b = battle;
    if (b == null || b.closed) return;
    b.closed = true;
    b.drops.clear();
    if (b.isRaid) {
      enterVault();
    } else {
      _openWaveClearModal();
    }
  }

  // ---------------------------------------------------------------------------
  // Treasure Hunt (Bonus Vault) - 100% Ad-Free
  // ---------------------------------------------------------------------------

  void enterVault() {
    final b = battle;
    if (b == null) return;
    screen = AppScreen.vault;
    activeModal = ModalKind.none;
    modalDismissible = true;
    b.closed = true;
    b.bombLoad.fillRange(0, b.bombLoad.length, 0.0);
    b.fallingBombs.clear();
    b.shots.clear();
    b.sparks.clear();
    b.fx.clear();
    b.drops.clear();
    b.dying.clear();
    b.enemies.clear();

    final types = List<int>.generate(GameConstants.vaultChestCount, (i) => i % 3)
      ..shuffle(_rng);
    final age = currentAgeIndex;
    final values = List<int>.generate(
      GameConstants.vaultChestCount,
      (i) => 10 + 2 * i + age * 4,
    )..shuffle(_rng);

    final chests = List<VaultChest>.generate(GameConstants.vaultChestCount, (i) {
      final col = i % 6;
      final row = i ~/ 6;
      return VaultChest(
        keyType: types[i],
        value: values[i],
        x: 37.0 + col * 70.0 + (_rng.nextDouble() - 0.5) * 8.0,
        y: 77.0 + row * 96.0 + (_rng.nextDouble() - 0.5) * 17.0,
        angle: (_rng.nextDouble() - 0.5) * 0.24,
      );
    });

    b.vault = VaultState(chests: chests);
    notifyListeners();
  }

  void _tickVault(double dt) {
    final b = battle;
    final v = b?.vault;
    if (b == null || v == null) return;

    _tickFlyingCoins(b, dt);
    for (final c in v.chests) {
      if (c.wrongShakeElapsed < 0.30) {
        c.wrongShakeElapsed += dt;
      }
    }

    if (v.done || hasModal) {
      notifyListeners();
      return;
    }

    v.remainingMs = math.max(0.0, v.remainingMs - dt * 1000.0);
    if (v.remainingMs <= 0.0) {
      _endVault();
    }
    notifyListeners();
  }

  void chooseVaultKey(int keyIndex) {
    final v = battle?.vault;
    if (v == null || v.done || hasModal) return;
    if (keyIndex == 3 && profile.masterKeys <= 0) {
      claimFreeVaultMasterKeys();
      return;
    }
    v.chosenKey = keyIndex.clamp(0, 3);
    audio.playSfx(GameSfx.click, volume: 0.45);
    notifyListeners();
  }

  void claimFreeVaultMasterKeys() {
    final v = battle?.vault;
    if (v == null || v.done || hasModal) return;
    if (profile.masterKeys > 0) {
      v.chosenKey = 3;
      notifyListeners();
      return;
    }
    if (!v.freeMasterGranted) {
      v.freeMasterGranted = true;
      profile.masterKeys += 5;
      v.chosenKey = 3;
      audio.playSfx(GameSfx.victory, volume: 0.7);
      audio.hapticMerge();
      saveProfile();
      showToast('Master Key · 5 uses ready!');
      notifyListeners();
    } else {
      showToast('Master Key bonus already claimed this vault');
    }
  }

  void tapVaultField(double x, double y) {
    final b = battle;
    final v = b?.vault;
    if (b == null || v == null || v.done || hasModal) return;

    int hitIndex = -1;
    for (int i = 0; i < v.chests.length; i++) {
      final c = v.chests[i];
      if ((x - c.x).abs() < 33.0 && (y - c.y).abs() < 38.0) {
        hitIndex = i;
        break;
      }
    }
    if (hitIndex < 0) return;

    final chest = v.chests[hitIndex];
    if (chest.opened) return;

    if (v.chosenKey != 3 && chest.keyType != v.chosenKey) {
      chest.wrongShakeElapsed = 0.0;
      v.statusText = 'Locked. Try another key.';
      audio.playSfx(GameSfx.error, volume: 0.65);
      audio.hapticLight();
      notifyListeners();
      return;
    }

    if (v.chosenKey == 3) {
      if (profile.masterKeys <= 0) return;
      profile.masterKeys--;
    }

    chest.opened = true;
    v.openedCount++;
    v.totalCoins += chest.value;
    v.statusText = 'Collected +${v.totalCoins} coins';
    pay(chest.value, 'Vault');
    for (int i = 0; i < 6; i++) {
      _spawnFlyingCoin(b, chest.x, chest.y + GameConstants.topBarHeight, i);
    }
    audio.playSfx(GameSfx.coin, volume: 0.75);
    audio.hapticLight();

    if (v.chosenKey == 3 && profile.masterKeys <= 0) {
      v.chosenKey = 0;
    }

    if (v.openedCount >= v.chests.length) {
      _endVault();
    }
    notifyListeners();
  }

  void _endVault() {
    final b = battle;
    final v = b?.vault;
    if (b == null || v == null || v.done) return;
    v.done = true;
    notifyListeners();
    _vaultEndTimer?.cancel();
    _vaultEndTimer = Timer(const Duration(milliseconds: 720), () {
      if (battle == b && screen == AppScreen.vault) {
        _openWaveClearModal();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Wave Settlement & Defeat (100% Ad-Free)
  // ---------------------------------------------------------------------------

  void _openWaveClearModal() {
    _restoreLoanSlots();
    pendingWaveReward = GameConstants.waveBaseReward(profile.wave);
    activeModal = ModalKind.waveClear;
    modalDismissible = false;
    audio.playSfx(GameSfx.victory);
    notifyListeners();
  }

  void claimWaveReward() {
    final b = battle;
    if (b == null) return;
    pay(pendingWaveReward, 'Wave');
    if (b.vault != null) {
      b.ordinaryChestCoins = 0;
      advanceAfterWave();
    } else {
      b.ordinaryChestCoins = 30;
      activeModal = ModalKind.ordinaryChest;
      modalDismissible = false;
      audio.playSfx(GameSfx.coin);
      notifyListeners();
    }
  }

  void openOrdinaryChest() {
    final b = battle;
    if (b == null) return;
    if (b.ordinaryChestCoins > 0) {
      pay(b.ordinaryChestCoins, 'Chest');
      b.ordinaryChestCoins = 0;
      audio.playSfx(GameSfx.coin);
    }
    advanceAfterWave();
  }

  void advanceAfterWave() {
    final b = battle;
    lastVictoryWasBoss = b?.isBoss ?? false;
    profile.wave++;
    saveProfile();
    activeModal = ModalKind.victory;
    modalDismissible = false;
    audio.playSfx(GameSfx.victory);
    notifyListeners();
  }

  void _triggerDefeat() {
    final b = battle;
    if (b == null) return;
    _restoreLoanSlots();
    b.hp = 0.0;
    activeModal = ModalKind.defeat;
    modalDismissible = false;
    audio.playSfx(GameSfx.boom);
    audio.hapticHeavy();
    notifyListeners();
  }

  bool get canReviveCurrentBattle {
    final b = battle;
    if (b == null) return false;
    return !b.reviveUsed && !b.isRift;
  }

  void reviveCurrentBattle() {
    final b = battle;
    if (b == null || !canReviveCurrentBattle) return;
    b.reviveUsed = true;
    b.hp = currentMaxWallHp * 0.5;
    audio.playSfx(GameSfx.merge);
    audio.hapticMerge();
    _forceCloseModal();
    showToast('Wall restored to 50%!');
  }

  void _applyDefeatWeaponRetention() {
    final b = battle;
    if (b != null && b.isRaid) {
      // Boss & Bomb Rift keep surviving gear; destroyed weapons stay lost
      saveProfile();
      return;
    }
    int best = 1;
    for (final v in profile.slots) {
      if (v > best) best = v;
    }
    profile.slots = List<int>.filled(GameConstants.totalSlots, 0);
    profile.slots[2] = best;
    saveProfile();
  }

  void retryAfterDefeat() {
    _applyDefeatWeaponRetention();
    startBattle();
  }

  void returnLobbyAfterDefeat() {
    _applyDefeatWeaponRetention();
    goHome();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _vaultEndTimer?.cancel();
    _wheelTimer?.cancel();
    audio.dispose();
    super.dispose();
  }
}
