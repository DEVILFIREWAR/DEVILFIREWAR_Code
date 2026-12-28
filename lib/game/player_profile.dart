import 'dart:math' as math;
import 'game_constants.dart';

class CoinLogEntry {
  final String reason;
  final int delta;
  final int balanceAfter;

  const CoinLogEntry({
    required this.reason,
    required this.delta,
    required this.balanceAfter,
  });

  Map<String, dynamic> toJson() => {
        'r': reason,
        'd': delta,
        'b': balanceAfter,
      };

  factory CoinLogEntry.fromJson(Map<String, dynamic> json) => CoinLogEntry(
        reason: (json['r'] as String?) ?? 'Record',
        delta: (json['d'] as num?)?.toInt() ?? 0,
        balanceAfter: (json['b'] as num?)?.toInt() ?? 0,
      );
}

class PlayerProfile {
  int gold;
  int wave;
  int wallLevel;
  List<int> slots;
  String name;
  int playerId;
  int avatar;
  List<int> seen;
  int kills;
  int nextFreeSpinMs;
  int dailyDays;
  String lastDailyDate;
  List<CoinLogEntry> logs;
  int orders;
  int orderWave;
  int healCount;
  int powerCount;
  int masterKeys;
  int freeSupplyReadyMs;
  int? pendingWheelIndex;
  int pendingWheelTier;
  bool sound;
  bool music;
  bool haptic;
  bool tutorialPending;

  PlayerProfile({
    this.gold = 120,
    this.wave = 1,
    this.wallLevel = 1,
    List<int>? slots,
    this.name = 'Ember',
    int? playerId,
    this.avatar = 61,
    List<int>? seen,
    this.kills = 0,
    this.nextFreeSpinMs = 0,
    this.dailyDays = 0,
    this.lastDailyDate = '',
    List<CoinLogEntry>? logs,
    this.orders = 0,
    this.orderWave = 1,
    this.healCount = 0,
    this.powerCount = 0,
    this.masterKeys = 0,
    this.freeSupplyReadyMs = 0,
    this.pendingWheelIndex,
    this.pendingWheelTier = 0,
    this.sound = true,
    this.music = false,
    this.haptic = true,
    this.tutorialPending = true,
  })  : slots = slots ?? List<int>.filled(GameConstants.totalSlots, 0),
        playerId = playerId ?? (100000 + math.Random().nextInt(900000)),
        seen = seen ?? <int>[],
        logs = logs ?? <CoinLogEntry>[];

  PlayerProfile clone() => PlayerProfile(
        gold: gold,
        wave: wave,
        wallLevel: wallLevel,
        slots: List<int>.from(slots),
        name: name,
        playerId: playerId,
        avatar: avatar,
        seen: List<int>.from(seen),
        kills: kills,
        nextFreeSpinMs: nextFreeSpinMs,
        dailyDays: dailyDays,
        lastDailyDate: lastDailyDate,
        logs: logs
            .map((e) => CoinLogEntry(
                  reason: e.reason,
                  delta: e.delta,
                  balanceAfter: e.balanceAfter,
                ))
            .toList(),
        orders: orders,
        orderWave: orderWave,
        healCount: healCount,
        powerCount: powerCount,
        masterKeys: masterKeys,
        freeSupplyReadyMs: freeSupplyReadyMs,
        pendingWheelIndex: pendingWheelIndex,
        pendingWheelTier: pendingWheelTier,
        sound: sound,
        music: music,
        haptic: haptic,
        tutorialPending: tutorialPending,
      );

  Map<String, dynamic> toJson({List<int>? overrideSlots}) => {
        'gold': gold,
        'wave': wave,
        'wallLevel': wallLevel,
        'slots': overrideSlots ?? slots,
        'name': name,
        'playerId': playerId,
        'avatar': avatar,
        'seen': seen,
        'kills': kills,
        'nextFreeSpinMs': nextFreeSpinMs,
        'dailyDays': dailyDays,
        'lastDailyDate': lastDailyDate,
        'logs': logs.map((e) => e.toJson()).toList(),
        'orders': orders,
        'orderWave': orderWave,
        'healCount': healCount,
        'powerCount': powerCount,
        'masterKeys': masterKeys,
        'freeSupplyReadyMs': freeSupplyReadyMs,
        'pendingWheelIndex': pendingWheelIndex,
        'pendingWheelTier': pendingWheelTier,
        'sound': sound,
        'music': music,
        'haptic': haptic,
        'tutorialPending': tutorialPending,
      };

  factory PlayerProfile.fromJson(Map<String, dynamic> json) {
    final rawSlots = (json['slots'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        List<int>.filled(GameConstants.totalSlots, 0);
    while (rawSlots.length < GameConstants.totalSlots) {
      rawSlots.add(0);
    }
    return PlayerProfile(
      gold: (json['gold'] as num?)?.toInt() ?? 120,
      wave: math.max(1, (json['wave'] as num?)?.toInt() ?? 1),
      wallLevel: math.max(1, (json['wallLevel'] as num?)?.toInt() ?? 1),
      slots: rawSlots.take(GameConstants.totalSlots).toList(),
      name: GameConstants.sanitizeNickname((json['name'] as String?) ?? 'Ember'),
      playerId: (json['playerId'] as num?)?.toInt(),
      avatar: (json['avatar'] as num?)?.toInt() ?? 61,
      seen: (json['seen'] as List?)?.map((e) => (e as num).toInt()).toList() ??
          <int>[],
      kills: (json['kills'] as num?)?.toInt() ?? 0,
      nextFreeSpinMs: (json['nextFreeSpinMs'] as num?)?.toInt() ?? 0,
      dailyDays: (json['dailyDays'] as num?)?.toInt() ?? 0,
      lastDailyDate: (json['lastDailyDate'] as String?) ?? '',
      logs: (json['logs'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(CoinLogEntry.fromJson)
              .take(GameConstants.maxCoinLogs)
              .toList() ??
          <CoinLogEntry>[],
      orders: (json['orders'] as num?)?.toInt() ?? 0,
      orderWave: (json['orderWave'] as num?)?.toInt() ?? 1,
      healCount: (json['healCount'] as num?)?.toInt() ?? 0,
      powerCount: (json['powerCount'] as num?)?.toInt() ?? 0,
      masterKeys: (json['masterKeys'] as num?)?.toInt() ?? 0,
      freeSupplyReadyMs: (json['freeSupplyReadyMs'] as num?)?.toInt() ?? 0,
      pendingWheelIndex: (json['pendingWheelIndex'] as num?)?.toInt(),
      pendingWheelTier: (json['pendingWheelTier'] as num?)?.toInt() ?? 0,
      sound: (json['sound'] as bool?) ?? true,
      music: (json['music'] as bool?) ?? false,
      haptic: (json['haptic'] as bool?) ?? true,
      tutorialPending: (json['tutorialPending'] as bool?) ?? true,
    );
  }
}
