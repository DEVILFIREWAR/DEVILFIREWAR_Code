import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

enum WaveMode {
  normal,
  elite,
  crystalRift,
  bombRift,
  boss,
}

extension WaveModeLabel on WaveMode {
  String get label {
    switch (this) {
      case WaveMode.normal:
        return 'Normal';
      case WaveMode.elite:
        return 'Elite';
      case WaveMode.crystalRift:
        return 'Crystal Rift';
      case WaveMode.bombRift:
        return 'Bomb Rift';
      case WaveMode.boss:
        return 'Boss';
    }
  }
}

class GameConstants {
  static const double logicalWidth = 430.0;
  static const double logicalHeight = 932.0;
  static const double topBarHeight = 62.0;
  static const double arenaHeight = 502.0;
  static const double hpBarHeight = 29.0;
  static const double rackHeight = 68.0;
  static const double midAreaHeight = 188.0;
  static const double bottomToolsHeight = 83.0;

  static const int totalSlots = 14;
  static const int equipSlots = 5;
  static const int storageSlots = 9;
  static const int maxWeaponTier = 20;
  static const int maxCoinLogs = 80;
  static const int wheelCooldownSec = 180;
  static const int freeSupplyCooldownSec = 60;
  static const double crystalRiftSeconds = 23.0;
  static const double bombRiftSeconds = 24.0;
  static const int vaultTotalMs = 45000;
  static const int vaultChestCount = 24;
  static const double coinPickupRadius = 34.0;
  static const double stuckWeaponChance = 0.32;
  static const int maxStuckWeapons = 3;

  static const String remotePrivacyUrl =
      'https://devilfirewar.github.io/DEVILFIREWAR/privacy-policy.html';
  static const String localPrivacyAsset = 'assets/html/privacy-policy.html';
  static const String supportEmail = 'support@devilfirewar.com';

  static const List<String> ageNames = [
    'Ash',
    'Lava',
    'Shadow',
    'Abyss',
    'Inferno',
  ];

  static const List<Color> ageTints = [
    Color(0x11410018),
    Color(0x29FF4700),
    Color(0x446307D6),
    Color(0x44006BEB),
    Color(0x44FF0000),
  ];

  static const List<Color> bossAuraColors = [
    Color(0xFFFFC15C),
    Color(0xFFFF7129),
    Color(0xFFD995FF),
    Color(0xFF73F3FF),
    Color(0xFFFF365A),
  ];

  static const List<Color> keyColors = [
    Color(0xFFEF5065),
    Color(0xFF48CCFF),
    Color(0xFF8DF472),
    Color(0xFFFFCF44),
  ];

  static const List<String> keyNames = ['Ruby', 'Frost', 'Jade', 'Master'];

  static const List<int> profileAvatars = [61, 20, 21, 40];

  static const Set<int> airEnemyIds = {
    20, 21, 25, 28, 30, 31, 33, 38, 42, 43, 44,
  };

  static const Set<int> spinningWeaponTiers = {
    2, 5, 6, 8, 10, 12, 14, 15, 18,
  };

  /// 8 equal slices on Rift Wheel:
  /// positive = coins, 0 = Power, -1 = Repair, -2 = offer tier weapon, -3 = offer+1 weapon
  static const List<int> wheelPrizes = [50, 0, 100, -1, 150, -2, 250, -3];

  /// 45 card names: 0..19 weapons, 20..39 demons, 40..44 bosses
  static const List<String> cardNames = [
    // 0..19 Weapons
    'Flint',
    'Hatchet',
    'Pike',
    'Ruby Blade',
    'Fire Maul',
    'Sun Axe',
    'Ember Spear',
    'Lava Hook',
    'Moon Fang',
    'Amethyst',
    'Gloom Pike',
    'Dusk Star',
    'Ice Lance',
    'Frost Mace',
    'Tide Hook',
    'Trident',
    'Blood Oath',
    'Solar Axe',
    'Royal Tip',
    'Hellfork',
    // 20..39 Demons
    'Cinder',
    'Scree',
    'Tusk',
    'Coalback',
    'Blaze Hound',
    'Soul Fire',
    'Wild Horn',
    'Basalt',
    'Wisp',
    'Night Fang',
    'Gargoyle',
    'Reaper',
    'Claw',
    'Kraken',
    'Ice Wolf',
    'Glacier',
    'Gold Guard',
    'One Eye',
    'Flare Lion',
    'Dark Knight',
    // 40..44 Bosses
    'Iron Ogre',
    'Lava Titan',
    'Shade Drake',
    'Abyss Lord',
    'Devil King',
  ];

  /// 68 base sprite asset paths indexed 0..67 matching the design spec.
  static const List<String> artPaths = [
    // 00..19 Weapons
    'assets/art/weapons/00_flint.webp',
    'assets/art/weapons/01_hatchet.webp',
    'assets/art/weapons/02_pike.webp',
    'assets/art/weapons/03_ruby_blade.webp',
    'assets/art/weapons/04_fire_maul.webp',
    'assets/art/weapons/05_sun_axe.webp',
    'assets/art/weapons/06_ember_spear.webp',
    'assets/art/weapons/07_lava_hook.webp',
    'assets/art/weapons/08_moon_fang.webp',
    'assets/art/weapons/09_amethyst.webp',
    'assets/art/weapons/10_gloom_pike.webp',
    'assets/art/weapons/11_dusk_star.webp',
    'assets/art/weapons/12_ice_lance.webp',
    'assets/art/weapons/13_frost_mace.webp',
    'assets/art/weapons/14_tide_hook.webp',
    'assets/art/weapons/15_trident.webp',
    'assets/art/weapons/16_blood_oath.webp',
    'assets/art/weapons/17_solar_axe.webp',
    'assets/art/weapons/18_royal_tip.webp',
    'assets/art/weapons/19_hellfork.webp',
    // 20..39 Demons
    'assets/art/demons/20_cinder.webp',
    'assets/art/demons/21_scree.webp',
    'assets/art/demons/22_tusk.webp',
    'assets/art/demons/23_coalback.webp',
    'assets/art/demons/24_blaze_hound.webp',
    'assets/art/demons/25_soul_fire.webp',
    'assets/art/demons/26_wild_horn.webp',
    'assets/art/demons/27_basalt.webp',
    'assets/art/demons/28_wisp.webp',
    'assets/art/demons/29_night_fang.webp',
    'assets/art/demons/30_gargoyle.webp',
    'assets/art/demons/31_reaper.webp',
    'assets/art/demons/32_claw.webp',
    'assets/art/demons/33_kraken.webp',
    'assets/art/demons/34_ice_wolf.webp',
    'assets/art/demons/35_glacier.webp',
    'assets/art/demons/36_gold_guard.webp',
    'assets/art/demons/37_one_eye.webp',
    'assets/art/demons/38_flare_lion.webp',
    'assets/art/demons/39_dark_knight.webp',
    // 40..44 Bosses
    'assets/art/bosses/40_iron_ogre.webp',
    'assets/art/bosses/41_lava_titan.webp',
    'assets/art/bosses/42_shade_drake.webp',
    'assets/art/bosses/43_abyss_lord.webp',
    'assets/art/bosses/44_devil_king.webp',
    // 45..52 Menu
    'assets/art/menu/45_daily_gift.webp',
    'assets/art/menu/46_wheel.webp',
    'assets/art/menu/47_book.webp',
    'assets/art/menu/48_shop.webp',
    'assets/art/menu/49_gear.webp',
    'assets/art/menu/50_help.webp',
    'assets/art/menu/51_coin.webp',
    'assets/art/menu/52_trophy.webp',
    // 53..60 Loot
    'assets/art/loot/53_crystal.webp',
    'assets/art/loot/54_bomb.webp',
    'assets/art/loot/55_chest.webp',
    'assets/art/loot/56_power.webp',
    'assets/art/loot/57_repair.webp',
    'assets/art/loot/58_coin_pile.webp',
    'assets/art/loot/59_shield.webp',
    'assets/art/loot/60_fire_sword.webp',
    // 61..62 Defence
    'assets/art/defence/61_hero.webp',
    'assets/art/defence/62_wall.webp',
    // 63..64 Brand
    'assets/art/brand/63_logo.webp',
    'assets/art/brand/64_banner.webp',
    // 65..67 Scenes
    'assets/art/scenes/65_splash.webp',
    'assets/art/scenes/66_lobby.webp',
    'assets/art/scenes/67_field.webp',
  ];

  /// 25 motion 4x4 sprite sheets corresponding to enemies 20..44 (index = enemyId - 20).
  static const List<String> motionPaths = [
    'assets/art/motion/20_cinder.webp',
    'assets/art/motion/21_scree.webp',
    'assets/art/motion/22_tusk.webp',
    'assets/art/motion/23_coalback.webp',
    'assets/art/motion/24_blaze_hound.webp',
    'assets/art/motion/25_soul_fire.webp',
    'assets/art/motion/26_wild_horn.webp',
    'assets/art/motion/27_basalt.webp',
    'assets/art/motion/28_wisp.webp',
    'assets/art/motion/29_night_fang.webp',
    'assets/art/motion/30_gargoyle.webp',
    'assets/art/motion/31_reaper.webp',
    'assets/art/motion/32_claw.webp',
    'assets/art/motion/33_kraken.webp',
    'assets/art/motion/34_ice_wolf.webp',
    'assets/art/motion/35_glacier.webp',
    'assets/art/motion/36_gold_guard.webp',
    'assets/art/motion/37_one_eye.webp',
    'assets/art/motion/38_flare_lion.webp',
    'assets/art/motion/39_dark_knight.webp',
    'assets/art/motion/40_iron_ogre.webp',
    'assets/art/motion/41_lava_titan.webp',
    'assets/art/motion/42_shade_drake.webp',
    'assets/art/motion/43_abyss_lord.webp',
    'assets/art/motion/44_devil_king.webp',
  ];

  static const String uiSlotGold = 'assets/art/ui/slot_gold.webp';
  static const String uiSlotStorage = 'assets/art/ui/slot_storage.webp';
  static const String uiPanelHeader = 'assets/art/ui/panel_header.webp';

  static int ageIndex(int wave) => math.min(4, math.max(0, (wave - 1) ~/ 10));

  static String eraTitle(int wave) =>
      wave > 50 ? 'Endless' : '${ageNames[ageIndex(wave)]} Age';

  static WaveMode waveMode(int wave) {
    switch (wave % 10) {
      case 0:
        return WaveMode.boss;
      case 3:
        return WaveMode.elite;
      case 5:
        return WaveMode.crystalRift;
      case 9:
        return WaveMode.bombRift;
      default:
        return WaveMode.normal;
    }
  }

  /// Benchmark tier B based solely on wave number.
  static int benchmarkTier(int wave) =>
      math.min(18, 1 + ((wave - 1) * 0.36).floor());

  /// Single-shot base weapon damage D(L) = round(10 * 1.33^(L-1)).
  static int weaponDamage(int tier) =>
      (10.0 * math.pow(1.33, tier - 1)).round();

  /// Fire interval in seconds: 0.94 - 0.11 * (L mod 4).
  static double weaponInterval(int tier) => 0.94 - (tier % 4) * 0.11;

  /// Max wall HP for wall level H: 100 + 40 * (H - 1).
  static int maxWallHp(int wallLevel) => 100 + 40 * (wallLevel - 1);

  static int wallUpgradeCost(int wallLevel) => 60 * wallLevel;

  /// Highest owned weapon tier T clamped to [3, 20], never using Crystal Rift loans.
  static int offerTier(List<int> realSlots) {
    int best = 3;
    for (final v in realSlots) {
      if (v > best) best = v;
    }
    return math.min(maxWeaponTier, best);
  }

  /// Forge output tier F = T - 2 (range 1..18).
  static int forgeTier(List<int> realSlots) => offerTier(realSlots) - 2;

  /// Hammer strikes required to forge one weapon: min(8, 3 + F).
  static int forgeStrikes(int fTier) => math.min(8, 3 + fTier);

  /// Paid weapon price for tier T and N prior paid weapon orders this wave:
  /// ceil((22 + 6 * (T - 3)) * (1 + 0.15 * N))
  static int weaponBuyPrice(int tTier, int ordersThisWave) {
    final baseCost = 22 + 6 * (tTier - 3);
    return ((baseCost * (100 + 15 * ordersThisWave)) / 100.0).ceil();
  }

  /// Sell refund: min(15, 5 * L).
  static int weaponSellValue(int tier) => math.min(15, 5 * tier);

  /// Base wave clear coin reward R = 40 + 2 * W.
  static int waveBaseReward(int wave) => 40 + 2 * wave;

  static double laneX(int lane) => 43.0 + 86.0 * lane;

  static int enemyCountForWave(int wave, WaveMode mode) {
    switch (mode) {
      case WaveMode.boss:
      case WaveMode.bombRift:
        return 1;
      case WaveMode.crystalRift:
        return 5;
      case WaveMode.normal:
      case WaveMode.elite:
        return 26 + math.min(24, (wave - 1) ~/ 2);
    }
  }

  static double enemyHpForWave(int wave, WaveMode mode, int enemyId) {
    final k = weaponDamage(benchmarkTier(wave)) * (1.0 + 0.025 * wave);
    switch (mode) {
      case WaveMode.boss:
        return (k * 35.0).ceilToDouble();
      case WaveMode.bombRift:
        return (k * 9.0).ceilToDouble();
      case WaveMode.crystalRift:
        return (k * 2.0).ceilToDouble();
      case WaveMode.elite:
        return (k * 6.75).ceilToDouble();
      case WaveMode.normal:
        final j = enemyId % 4;
        return (k * (2.7 + j * 0.4) * 1.4).ceilToDouble();
    }
  }

  static double enemySpeedForWave(int wave, WaveMode mode, int enemyId) {
    if (mode == WaveMode.crystalRift || mode == WaveMode.bombRift) return 0.0;
    if (mode == WaveMode.boss) return 15.0;
    final j = enemyId % 4;
    return 19.0 + j * 3.0 + math.min(14.0, wave * 0.35);
  }

  static int enemyWallDamage(int wave, WaveMode mode) {
    final base = mode == WaveMode.boss ? 22 : 6;
    return (base * (1.0 + wave * 0.04)).ceil();
  }

  static String sanitizeNickname(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '').trim();
    if (cleaned.isEmpty) return 'Ember';
    return cleaned.length > 10 ? cleaned.substring(0, 10) : cleaned;
  }

  static String dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
