import 'game_constants.dart';

class StuckWeapon {
  final double offsetX;
  final int artIndex;

  const StuckWeapon({required this.offsetX, required this.artIndex});
}

class EnemyEntity {
  final int lane;
  final int id;
  final double x;
  double y;
  double hp;
  final double maxHp;
  final double size;
  final List<StuckWeapon> stuck;
  double attackCooldown;
  bool attacking;
  double flash;
  final double phase;
  double fade;

  EnemyEntity({
    required this.lane,
    required this.id,
    required this.x,
    required this.y,
    required this.hp,
    required this.maxHp,
    required this.size,
    required this.phase,
  })  : stuck = <StuckWeapon>[],
        attackCooldown = 0.0,
        attacking = false,
        flash = 0.0,
        fade = 0.0;
}

class ProjectileEntity {
  final bool isBomb;
  final int lane;
  final double x;
  double y;
  final int tier;
  final double damage;
  double age;
  double bombProgress;

  ProjectileEntity({
    required this.isBomb,
    required this.lane,
    required this.x,
    required this.y,
    this.tier = 1,
    this.damage = 0,
  })  : age = 0.0,
        bombProgress = 0.0;
}

class FallingBomb {
  final int slotIndex;
  double progress;
  final double startX;
  final double startY;
  final double destX;
  final double destY;

  FallingBomb({
    required this.slotIndex,
    required this.startX,
    required this.startY,
    required this.destX,
    required this.destY,
  }) : progress = 0.0;
}

class CoinDrop {
  final double targetX;
  final double targetY;
  final double fromX;
  final double fromY;
  final double spawnedAt;
  final double phase;
  final int value;
  double currentX;
  double currentY;

  CoinDrop({
    required this.targetX,
    required this.targetY,
    required this.fromX,
    required this.fromY,
    required this.spawnedAt,
    required this.phase,
    required this.value,
  })  : currentX = fromX,
        currentY = fromY;
}

class FloatingFx {
  final double x;
  final double y;
  final String text;
  double remaining;
  final bool isCoin;

  FloatingFx({
    required this.x,
    required this.y,
    required this.text,
    required this.remaining,
    this.isCoin = false,
  });
}

class SparkParticle {
  double x;
  double y;
  final double vx;
  double vy;
  double remaining;
  final int colorValue;

  SparkParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.remaining,
    required this.colorValue,
  });
}

class BlastRing {
  final double x;
  final double y;
  double remaining;

  BlastRing({required this.x, required this.y, this.remaining = 0.4});
}

class FlyingCoinAnim {
  final int id;
  final double startX;
  final double startY;
  final double ctrlX;
  final double ctrlY;
  final double duration;
  double elapsed;

  FlyingCoinAnim({
    required this.id,
    required this.startX,
    required this.startY,
    required this.ctrlX,
    required this.ctrlY,
    this.duration = 0.46,
    this.elapsed = 0.0,
  });
}

class SlotBurstAnim {
  final int slotIndex;
  double elapsed;
  final double duration;

  SlotBurstAnim({
    required this.slotIndex,
    this.elapsed = 0.0,
    this.duration = 0.48,
  });
}

class VaultChest {
  final int keyType; // 0: Ruby, 1: Frost, 2: Jade
  final int value;
  bool opened;
  final double x;
  final double y;
  final double angle;
  double wrongShakeElapsed;

  VaultChest({
    required this.keyType,
    required this.value,
    required this.x,
    required this.y,
    required this.angle,
  })  : opened = false,
        wrongShakeElapsed = 1.0;
}

class VaultState {
  double remainingMs;
  int chosenKey;
  final List<VaultChest> chests;
  int openedCount;
  int totalCoins;
  bool done;
  bool freeMasterGranted;
  String statusText;

  VaultState({
    required this.chests,
  })  : remainingMs = GameConstants.vaultTotalMs.toDouble(),
        chosenKey = 0,
        openedCount = 0,
        totalCoins = 0,
        done = false,
        freeMasterGranted = false,
        statusText = 'Each chest opens with one key.';
}

class BattleState {
  final WaveMode mode;
  double hp;
  double time;
  int remainingSpawns;
  final int totalTargets;
  double spawnCooldown;
  final List<EnemyEntity> enemies;
  final List<EnemyEntity> dying;
  final List<ProjectileEntity> shots;
  final List<double> laneCooldowns;
  final List<double> laneRecoil;
  final List<double> slotMergeBounce;
  double powerRemaining;
  final List<CoinDrop> drops;
  int earnedPickup;
  bool coinTipShown;
  int forgeTaps;
  double lastForgeStrikeTime;
  final List<double> bombLoad;
  final List<FallingBomb> fallingBombs;
  double bossPitchCooldown;
  int bossVolley;
  final List<SparkParticle> sparks;
  final List<FloatingFx> fx;
  final List<BlastRing> blasts;
  final List<SlotBurstAnim> slotBursts;
  final List<FlyingCoinAnim> flyingCoins;
  double wallShake;
  final double timeLimit;
  bool sweeping;
  double sweepClearDelay;
  bool closed;
  bool reviveUsed;
  int ordinaryChestCoins;
  List<int>? heldRealSlots;
  int? forcedEnemyId;
  VaultState? vault;

  BattleState({
    required this.mode,
    required this.hp,
    required this.totalTargets,
    required this.timeLimit,
  })  : time = 0.0,
        remainingSpawns = totalTargets,
        spawnCooldown = 0.0,
        enemies = <EnemyEntity>[],
        dying = <EnemyEntity>[],
        shots = <ProjectileEntity>[],
        laneCooldowns = List<double>.filled(5, 0.0),
        laneRecoil = List<double>.filled(5, 0.0),
        slotMergeBounce = List<double>.filled(GameConstants.totalSlots, 0.0),
        powerRemaining = 0.0,
        drops = <CoinDrop>[],
        earnedPickup = 0,
        coinTipShown = false,
        forgeTaps = 0,
        lastForgeStrikeTime = -10.0,
        bombLoad = List<double>.filled(GameConstants.totalSlots, 0.0),
        fallingBombs = <FallingBomb>[],
        bossPitchCooldown = 0.8,
        bossVolley = 0,
        sparks = <SparkParticle>[],
        fx = <FloatingFx>[],
        blasts = <BlastRing>[],
        slotBursts = <SlotBurstAnim>[],
        flyingCoins = <FlyingCoinAnim>[],
        wallShake = 0.0,
        sweeping = false,
        sweepClearDelay = 0.0,
        closed = false,
        reviveUsed = false,
        ordinaryChestCoins = 0;

  bool get isRift => mode == WaveMode.crystalRift || mode == WaveMode.bombRift;
  bool get isBombRift => mode == WaveMode.bombRift;
  bool get isBoss => mode == WaveMode.boss;
  bool get isRaid => isBombRift || isBoss;

  int get groundCoinsTotal =>
      drops.fold<int>(0, (sum, item) => sum + item.value);

  bool hasBomb(int slotIndex) =>
      slotIndex >= 0 && slotIndex < bombLoad.length && bombLoad[slotIndex] > 0;

  int get storedBombCount {
    int count = 0;
    for (int i = 5; i < GameConstants.totalSlots; i++) {
      if (bombLoad[i] > 0) count++;
    }
    return count;
  }

  bool get anyArmedBomb {
    for (int i = 0; i < 5; i++) {
      if (bombLoad[i] > 0) return true;
    }
    return false;
  }
}
