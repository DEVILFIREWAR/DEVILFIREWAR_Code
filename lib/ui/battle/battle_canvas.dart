import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../game/battle_models.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../../game/sprite_cache.dart';

/// Computed layout geometry shared between [BattleScreen] and [SkyEffectsPainter]
/// so arenas, controls, overlays, and flying effects align on any aspect ratio.
class BattleLayoutMetrics {
  final double screenWidth;
  final double screenHeight;
  final double safeTop;
  final double safeBottom;
  final double topBarContentHeight;
  final double arenaLeft;
  final double arenaWidth;
  final double arenaHeight;
  final double hpBarHeight;
  final double rackHeight;
  final double midAreaHeight;
  final double gridSize;
  final double bottomToolsHeight;
  final bool compact;

  const BattleLayoutMetrics({
    required this.screenWidth,
    required this.screenHeight,
    required this.safeTop,
    required this.safeBottom,
    required this.topBarContentHeight,
    required this.arenaLeft,
    required this.arenaWidth,
    required this.arenaHeight,
    required this.hpBarHeight,
    required this.rackHeight,
    required this.midAreaHeight,
    required this.gridSize,
    required this.bottomToolsHeight,
    required this.compact,
  });

  factory BattleLayoutMetrics.compute(Size screenSize, EdgeInsets padding) {
    final safeTop = padding.top;
    final safeBottom = padding.bottom;
    final usableH = math.max(500.0, screenSize.height - safeTop - safeBottom);
    final compact = usableH < 810.0;

    final topBarContentH = usableH >= 900.0
        ? GameConstants.topBarHeight
        : (compact ? 54.0 : 58.0);
    final hpBarH = compact ? 26.0 : GameConstants.hpBarHeight;
    final rackH = compact ? 60.0 : GameConstants.rackHeight;
    final gridSize = compact ? 156.0 : 178.0;
    final midAreaH = compact ? 164.0 : GameConstants.midAreaHeight;
    final bottomToolsH = compact ? 72.0 : GameConstants.bottomToolsHeight;

    final lowerContentH = hpBarH + rackH + midAreaH + bottomToolsH;
    final arenaH = math.max(
      260.0,
      screenSize.height - safeTop - topBarContentH - lowerContentH - safeBottom,
    );

    final playfieldW = math.min(screenSize.width, GameConstants.logicalWidth);
    final arenaLeft = (screenSize.width - playfieldW) * 0.5;

    return BattleLayoutMetrics(
      screenWidth: screenSize.width,
      screenHeight: screenSize.height,
      safeTop: safeTop,
      safeBottom: safeBottom,
      topBarContentHeight: topBarContentH,
      arenaLeft: arenaLeft,
      arenaWidth: playfieldW,
      arenaHeight: arenaH,
      hpBarHeight: hpBarH,
      rackHeight: rackH,
      midAreaHeight: midAreaH,
      gridSize: gridSize,
      bottomToolsHeight: bottomToolsH,
      compact: compact,
    );
  }

  double get topBarTotalHeight => safeTop + topBarContentHeight;
  double get arenaTop => topBarTotalHeight;
  double get arenaBottom => arenaTop + arenaHeight;
  double get sweepTop => arenaBottom + hpBarHeight;
  double get rackCenterY => arenaBottom + hpBarHeight + rackHeight * 0.5;
  double get storageTop =>
      arenaBottom + hpBarHeight + rackHeight + (midAreaHeight - gridSize) * 0.5;
  double get storageLeft => arenaLeft + (arenaWidth - gridSize) * 0.5;

  Offset get walletCenter =>
      Offset(arenaLeft + 64.0, safeTop + topBarContentHeight * 0.5);

  Offset arenaToScreen(double logicalX, double logicalY) {
    return Offset(
      arenaLeft + (logicalX / GameConstants.logicalWidth) * arenaWidth,
      arenaTop + (logicalY / GameConstants.arenaHeight) * arenaHeight,
    );
  }

  Offset screenLocalToArenaLogical(Offset local) {
    return Offset(
      (local.dx / arenaWidth) * GameConstants.logicalWidth,
      (local.dy / arenaHeight) * GameConstants.arenaHeight,
    );
  }

  Offset slotCenter(int slotIndex) {
    if (slotIndex < 5) {
      final innerW = arenaWidth - 10.0;
      final slotW = (innerW - 28.0) / 5.0;
      final x = arenaLeft + 5.0 + slotIndex * (slotW + 7.0) + slotW * 0.5;
      return Offset(x, rackCenterY);
    }
    final sIdx = slotIndex - 5;
    final col = sIdx % 3;
    final row = sIdx ~/ 3;
    final spacing = compact ? 4.0 : 5.0;
    final cell = (gridSize - spacing * 2.0) / 3.0;
    final x = storageLeft + col * (cell + spacing) + cell * 0.5;
    final y = storageTop + row * (cell + spacing) + cell * 0.5;
    return Offset(x, y);
  }
}

void _drawCoverImage(Canvas canvas, ui.Image img, Rect dst) {
  final srcW = img.width.toDouble();
  final srcH = img.height.toDouble();
  final srcAspect = srcW / srcH;
  final dstAspect = dst.width / dst.height;

  Rect src;
  if (srcAspect > dstAspect) {
    final cropW = srcH * dstAspect;
    src = Rect.fromLTWH((srcW - cropW) * 0.5, 0, cropW, srcH);
  } else {
    final cropH = srcW / dstAspect;
    src = Rect.fromLTWH(0, (srcH - cropH) * 0.5, srcW, cropH);
  }

  canvas.drawImageRect(
    img,
    src,
    dst,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

class BattlefieldPainter extends CustomPainter {
  final GameController controller;
  final SpriteCache sprites;

  BattlefieldPainter({
    required this.controller,
    required this.sprites,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final b = controller.battle;
    if (b == null) return;

    final sx = size.width / GameConstants.logicalWidth;
    final sy = size.height / GameConstants.arenaHeight;
    final u = math.min(sx, sy).clamp(0.76, 1.08);
    double px(double lx) => lx * sx;
    double py(double ly) => ly * sy;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // 1. Arena background (67_field) + Era atmospheric tint
    final fieldImg = sprites.getBase(67);
    if (fieldImg != null) {
      _drawCoverImage(canvas, fieldImg, Offset.zero & size);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = GameConstants.ageTints[controller.currentAgeIndex],
    );

    final hudH = 30.0 * u;

    // 2. Five defense lanes with empty-lane red danger pulse & selected highlight
    final laneTop = hudH;
    final laneBottom = py(432.0);
    final laneH = math.max(0.0, laneBottom - laneTop);
    for (int lane = 0; lane < 5; lane++) {
      final lx = GameConstants.laneX(lane);
      final hasEnemy = b.enemies.any((m) => m.lane == lane && m.hp > 0);
      final isDanger = hasEnemy && controller.profile.slots[lane] == 0 && !b.isBombRift;

      Color laneColor;
      if (isDanger) {
        final alpha = (0.15 + math.sin(b.time * 6.0) * 0.08).clamp(0.05, 0.35);
        laneColor = Color.fromRGBO(246, 50, 24, alpha);
      } else if (controller.selectedSlot == lane) {
        laneColor = const Color(0x45FFD03C);
      } else if (lane.isOdd) {
        laneColor = const Color(0x331E103B);
      } else {
        laneColor = const Color(0x08FFB346);
      }
      canvas.drawRect(
        Rect.fromLTWH(px(lx - 42), laneTop, 84 * sx, laneH),
        Paint()..color = laneColor,
      );

      // Lane dashed dividers
      if (lane < 4) {
        final divPaint = Paint()..color = const Color(0x55FFCB98);
        final divX = px(lx + 42);
        for (double y = laneTop + 10 * u; y < py(427.0); y += 17 * u) {
          canvas.drawRect(Rect.fromLTWH(divX, y, 1.5 * u, 8 * u), divPaint);
        }
      }

      if (isDanger) {
        _drawOutlinedText(canvas, '!', px(lx), py(420.0), const Color(0xFFFFB54A), 24 * u);
      }
    }

    // 3. Ground coin drops
    _drawCoinDrops(canvas, b, sx, sy, u);

    // 4. Alive enemies + dying enemies
    final renderList = <EnemyEntity>[
      ...b.enemies.where((m) => m.hp > 0),
      ...b.dying,
    ]..sort((a, c) => a.y.compareTo(c.y));
    for (final m in renderList) {
      _drawEnemy(canvas, m, b, sx, sy, u, hudH);
    }

    // 5. Impact sparks
    for (final q in b.sparks) {
      canvas.drawRect(
        Rect.fromLTWH(px(q.x), py(q.y), 3.2 * u, 3.2 * u),
        Paint()..color = Color(q.colorValue),
      );
    }

    // 6. Wall battlements (5 segments) + Lane numbers + Guardian Hero
    final shakeY = b.wallShake * 20.0 * u;
    for (int lane = 0; lane < 5; lane++) {
      final lx = GameConstants.laneX(lane);
      _drawBase(canvas, 62, px(lx), py(463.0) + shakeY, 90 * sx, 58 * u);
      _drawOutlinedText(canvas, '${lane + 1}', px(lx), py(478.0), const Color(0xFFFFE7B0), 14 * u);
    }
    _drawBase(canvas, 61, px(215.0), py(446.0) + shakeY * 0.4, 56 * u, 56 * u);

    // 7. Weapon projectiles & counter-thrown bombs
    for (final o in b.shots) {
      _drawProjectile(canvas, o, b, sx, sy, u);
    }

    // 8. Bomb explosion shockwave rings
    for (final ring in b.blasts) {
      final radius = (0.4 - ring.remaining) * 125.0 * u;
      canvas.drawCircle(
        Offset(px(ring.x), py(ring.y)),
        math.max(2.0, radius),
        Paint()
          ..color = const Color(0xFFFFBC40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, 8.0 * ring.remaining * u),
      );
    }

    // 9. Floating damage & coin pickup numbers
    for (final fx in b.fx) {
      final fxX = px(fx.x);
      final fxY = py(fx.y);
      if (fx.isCoin) {
        _drawBase(canvas, 51, fxX - 22 * u, fxY + (26 * fx.remaining - 6) * u, 20 * u, 20 * u);
      }
      _drawOutlinedText(
        canvas,
        fx.text,
        fxX,
        fxY + (-14 + 30 * fx.remaining) * u,
        fx.isCoin ? const Color(0xFFFFDC55) : Colors.white,
        16 * u,
      );
    }

    // 10. Top translucent battle wave status bar
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, hudH),
      Paint()..color = const Color(0xCC140721),
    );
    String hudText;
    if (b.isRift) {
      final secs = math.max(0, (b.timeLimit - b.time).ceil());
      if (b.isBombRift) {
        final curHp = b.enemies.isNotEmpty ? math.max(0.0, b.enemies.first.hp) : 0.0;
        final maxHp = b.enemies.isNotEmpty ? b.enemies.first.maxHp : 1.0;
        final hits = (9 - (curHp * 9 / maxHp).round()).clamp(0, 9);
        hudText = '${b.mode.label}   ·   ${secs}s   ·   $hits/9';
      } else {
        final broken = (5 - b.remainingSpawns - b.enemies.length).clamp(0, 5);
        hudText = '${b.mode.label}   ·   ${secs}s   ·   $broken/5';
      }
    } else {
      final left = b.remainingSpawns + b.enemies.length;
      hudText = '${b.mode.label}   ·   $left left';
    }
    _drawOutlinedText(canvas, hudText, size.width * 0.5, hudH * 0.56, const Color(0xFFFFE88F), 15 * u);

    canvas.restore();
  }

  void _drawCoinDrops(Canvas canvas, BattleState b, double sx, double sy, double u) {
    final coinImg = sprites.getBase(51);
    for (final a in b.drops) {
      final uAnim = ((b.time - a.spawnedAt) / 0.37).clamp(0.0, 1.0);
      final lx = a.fromX + (a.targetX - a.fromX) * uAnim;
      final ly = a.fromY + (a.targetY - a.fromY) * uAnim - 37.0 * math.sin(uAnim * math.pi);
      a.currentX = lx;
      a.currentY = ly;

      final x = lx * sx;
      final y = ly * sy;
      final pulse = math.sin(b.time * 3.0 + a.phase);
      final r = (10.0 + pulse) * u;

      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y + 8 * u), width: 20 * u, height: 8 * u),
        Paint()..color = const Color(0xBB1A091A),
      );
      if (coinImg != null) {
        _drawImageRect(
          canvas,
          coinImg,
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: 20 * u),
        );
      } else {
        canvas.drawCircle(Offset(x, y), 9 * u, Paint()..color = const Color(0xFFFFD54F));
      }
      if (pulse > 0.90) {
        final glint = Paint()..color = const Color(0xFFFFF9AC);
        canvas.drawRect(Rect.fromLTWH(x + 4 * u, y - 12 * u, 1.8 * u, 10 * u), glint);
        canvas.drawRect(Rect.fromLTWH(x, y - 8 * u, 10 * u, 1.8 * u), glint);
      }
    }
  }

  void _drawEnemy(
    Canvas canvas,
    EnemyEntity m,
    BattleState b,
    double sx,
    double sy,
    double u,
    double hudH,
  ) {
    final s = m.size * u;
    final isAir = GameConstants.airEnemyIds.contains(m.id);
    final isBoss = m.id >= 40 && m.id <= 44;
    final t = b.time * (isBoss ? 5.0 : isAir ? 7.0 : 9.0) + m.phase;
    final atkPhase = m.attacking ? math.max(0.0, 1.0 - m.attackCooldown) : 0.0;
    final contact = m.attacking
        ? math.sin(math.pi * math.min(1.0, atkPhase / 0.38))
        : 0.0;
    final isCast = isBoss && b.isRaid && b.bossPitchCooldown < 0.58 && b.bossPitchCooldown >= 0;
    final charge = isCast ? 1.0 - b.bossPitchCooldown / 0.58 : 0.0;
    final wind = isCast ? math.sin(charge * math.pi) : 0.0;
    final flashAmt = math.max(0.0, m.flash * 5.0);
    final fade = m.fade > 0 ? (m.fade / 0.44).clamp(0.0, 1.0) : 1.0;

    final dy = (m.fade > 0
            ? (1.0 - fade) * 24.0
            : isAir
                ? math.sin(t * 0.87) * 7.0
                : -math.sin(t).abs() * 3.0) *
        u;
    final baseX = m.x * sx;
    final baseY = m.y * sy;
    final x = baseX + math.sin(t) * (isAir ? 4.0 : 2.0) * u;
    final y = baseY + dy + (contact * 12.0 - wind * 12.0 - flashAmt * 6.0) * u;

    int frame = (t * 1.4).floor() % 8;
    if (m.attacking) {
      frame = atkPhase < 0.23
          ? 11
          : atkPhase < 0.46
              ? 12
              : atkPhase < 0.8
                  ? 8
                  : 9;
    }
    if (isCast) {
      frame = charge < 0.38 ? 13 : charge < 0.84 ? 14 : 15;
    }
    if (m.flash > 0.14 && !isCast) {
      frame = 12;
    }

    canvas.save();
    if (fade < 1.0) {
      canvas.saveLayer(
        Rect.fromCenter(center: Offset(x, y), width: s * 2.2, height: s * 2.2),
        Paint()..color = Color.fromRGBO(255, 255, 255, fade),
      );
    }

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(baseX, baseY + s * 0.43),
        width: s * (0.74 + (dy / u) * 0.006),
        height: s * 0.17,
      ),
      Paint()..color = const Color(0x88090216),
    );

    // Boss elemental aura ring
    if (isBoss) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, baseY + s * 0.40),
          width: s * (0.96 + wind * 0.44),
          height: s * 0.23,
        ),
        Paint()
          ..color = GameConstants.bossAuraColors[(m.id - 40).clamp(0, 4)]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * u,
      );
    }

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(
      (1.0 - fade) * 0.66 +
          (m.attacking ? 0.06 * contact : 0.018 * math.sin(t)) -
          0.13 * wind,
    );
    canvas.scale(1.0 + 0.08 * wind + 0.055 * contact, 1.0 - 0.06 * contact);

    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (flashAmt > 0.6) {
      paint.colorFilter = const ColorFilter.mode(
        Color(0x99FFFFFF),
        BlendMode.srcATop,
      );
    }

    final sheet = sprites.getMotionForEnemy(m.id);
    if (sheet != null) {
      final cellW = sheet.width / 4.0;
      final cellH = sheet.height / 4.0;
      final src = Rect.fromLTWH(
        (frame % 4) * cellW,
        (frame ~/ 4) * cellH,
        cellW,
        cellH,
      );
      final q = s / 0.785;
      final dst = Rect.fromCenter(center: Offset.zero, width: q, height: q);
      canvas.drawImageRect(sheet, src, dst, paint);
    } else {
      final img = sprites.getBase(m.id);
      if (img != null) {
        final dst = Rect.fromCenter(center: Offset.zero, width: s, height: s);
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          dst,
          paint,
        );
      }
    }

    if (isCast) {
      _drawBase(
        canvas,
        54,
        32 * u,
        (-14 - wind * 38) * u,
        (26 + 7 * wind) * u,
        (26 + 7 * wind) * u,
        angle: wind,
      );
    }

    // Stuck weapons attached to enemy body
    for (final st in m.stuck) {
      _drawBase(
        canvas,
        st.artIndex,
        st.offsetX * u,
        s * 0.18,
        29 * u,
        29 * u,
        angle: st.offsetX / 45.0 - 0.76,
      );
    }

    canvas.restore();
    if (fade < 1.0) {
      canvas.restore();
    }
    canvas.restore();

    // Enemy HP bar
    if (m.fade <= 0) {
      final barY = math.max(hudH + 2.0, y - s * 0.51 - 6.0 * u);
      final ratio = (m.hp / m.maxHp).clamp(0.0, 1.0);
      final barH = 6.5 * u;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - s / 2, barY, s, barH),
          Radius.circular(3 * u),
        ),
        Paint()..color = const Color(0xFF230B17),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - s / 2 + 0.5, barY + 0.5, math.max(0.0, (s - 1) * ratio), math.max(1.0, barH - 1.0)),
          Radius.circular(3 * u),
        ),
        Paint()..color = isBoss ? const Color(0xFFFFA028) : const Color(0xFFF94245),
      );
    }
  }

  void _drawProjectile(
    Canvas canvas,
    ProjectileEntity o,
    BattleState b,
    double sx,
    double sy,
    double u,
  ) {
    if (o.isBomb) {
      final t = o.bombProgress;
      final targetY = b.enemies.isNotEmpty ? b.enemies.first.y : 95.0;
      final px = (o.x + (215.0 - o.x) * t) * sx;
      final py = (457.0 + (targetY - 457.0) * t - 105.0 * math.sin(t * math.pi)) * sy;
      _drawBase(canvas, 54, px, py, 38 * u, 38 * u, angle: t * 7.0);
      return;
    }

    final ox = o.x * sx;
    final oy = o.y * sy;
    final isAxe = GameConstants.spinningWeaponTiers.contains(o.tier);
    final isFire = o.tier > 15 || o.tier == 7;
    final isFrost = o.tier > 9 && !isFire;
    final col = isFire
        ? const Color(0xFFFF6B1A)
        : isFrost
            ? const Color(0xFF4ADEFF)
            : const Color(0xFFF9BF63);

    final rot = isAxe ? o.age * 14.0 : -0.8 + 0.11 * math.sin(o.age * 10.0);
    final arc = math.sin(math.min(1.0, o.age / 0.6) * math.pi);

    // Tapered glowing motion trail
    final trail = Path()
      ..moveTo(ox - 5.5 * u, oy)
      ..lineTo(ox + 5.5 * u, oy)
      ..lineTo(ox + arc * 6.0 * u, oy + 59.0 * u)
      ..close();
    canvas.drawPath(
      trail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [col, col.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(ox - 8 * u, oy, 16 * u, 61 * u)),
    );

    if (isAxe) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(ox, oy), radius: 19 * u),
        rot - 2.0,
        2.0,
        false,
        Paint()
          ..color = col.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * u,
      );
    }

    // Soft aura glow behind weapon projectile
    canvas.drawCircle(
      Offset(ox, oy),
      18 * u,
      Paint()
        ..color = col.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    final sz = (36.0 + arc * 10.0) * u;
    _drawBase(canvas, o.tier - 1, ox, oy, sz, sz, angle: rot);
  }

  void _drawBase(
    Canvas canvas,
    int artIdx,
    double cx,
    double cy,
    double w,
    double h, {
    double angle = 0.0,
  }) {
    final img = sprites.getBase(artIdx);
    if (img == null) return;
    canvas.save();
    canvas.translate(cx, cy);
    if (angle != 0.0) canvas.rotate(angle);
    _drawImageRect(
      canvas,
      img,
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
    );
    canvas.restore();
  }

  void _drawImageRect(Canvas canvas, ui.Image img, Rect dst) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _drawOutlinedText(
    Canvas canvas,
    String text,
    double cx,
    double cy,
    Color color,
    double fontSize,
  ) {
    final strokeTp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.8
            ..color = const Color(0xFF240B20),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final fillTp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pos = Offset(cx - fillTp.width / 2, cy - fillTp.height / 2);
    strokeTp.paint(canvas, pos);
    fillTp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant BattlefieldPainter oldDelegate) => true;
}

/// CustomPainter for the 24-chest Treasure Hunt (Bonus Vault) ground arena.
class VaultFieldPainter extends CustomPainter {
  final GameController controller;
  final SpriteCache sprites;

  VaultFieldPainter({required this.controller, required this.sprites});

  @override
  void paint(Canvas canvas, Size size) {
    final v = controller.battle?.vault;
    if (v == null) return;

    final sx = size.width / GameConstants.logicalWidth;
    final sy = size.height / GameConstants.arenaHeight;
    final u = math.min(sx, sy).clamp(0.76, 1.08);
    double px(double lx) => lx * sx;
    double py(double ly) => ly * sy;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Arena ground + Era tint
    final field = sprites.getBase(67);
    if (field != null) {
      _drawCoverImage(canvas, field, Offset.zero & size);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = GameConstants.ageTints[controller.currentAgeIndex],
    );

    final chestImg = sprites.getBase(55);
    final coinPileImg = sprites.getBase(58);

    // 24 identical unmarked chests (no color hints, no key clues!)
    for (final z in v.chests) {
      final dtMs = z.wrongShakeElapsed * 1000.0;
      final shake = dtMs < 270.0
          ? math.sin(dtMs * 0.088) * 5.0 * (1.0 - dtMs / 270.0) * u
          : 0.0;
      canvas.save();
      canvas.translate(px(z.x) + shake, py(z.y));

      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, 21 * u), width: 58 * u, height: 16 * u),
        Paint()..color = const Color(0xA613051F),
      );

      if (z.opened) {
        if (coinPileImg != null) {
          canvas.drawImageRect(
            coinPileImg,
            Rect.fromLTWH(0, 0, coinPileImg.width.toDouble(), coinPileImg.height.toDouble()),
            Rect.fromLTWH(-23 * u, -23 * u, 46 * u, 38 * u),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
        _paintText(canvas, '+${z.value}', 0, 26 * u, 15 * u);
      } else {
        canvas.rotate(z.angle);
        if (chestImg != null) {
          canvas.drawImageRect(
            chestImg,
            Rect.fromLTWH(0, 0, chestImg.width.toDouble(), chestImg.height.toDouble()),
            Rect.fromLTWH(-31 * u, -31 * u, 62 * u, 62 * u),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
      }
      canvas.restore();
    }

    // Wall & Hero retained at bottom of battlefield
    final wallImg = sprites.getBase(62);
    if (wallImg != null) {
      for (int lane = 0; lane < 5; lane++) {
        final lx = px(GameConstants.laneX(lane));
        canvas.drawImageRect(
          wallImg,
          Rect.fromLTWH(0, 0, wallImg.width.toDouble(), wallImg.height.toDouble()),
          Rect.fromCenter(center: Offset(lx, py(463.0)), width: 90 * sx, height: 58 * u),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
    }
    final heroImg = sprites.getBase(61);
    if (heroImg != null) {
      canvas.drawImageRect(
        heroImg,
        Rect.fromLTWH(0, 0, heroImg.width.toDouble(), heroImg.height.toDouble()),
        Rect.fromCenter(center: Offset(px(215.0), py(446.0)), width: 56 * u, height: 56 * u),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    canvas.restore();
  }

  void _paintText(Canvas canvas, String txt, double x, double y, double fontSize) {
    final s = TextPainter(
      text: TextSpan(
        text: txt,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.8
            ..color = const Color(0xFF270910),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final f = TextPainter(
      text: TextSpan(
        text: txt,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: const Color(0xFFFFE18A),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pos = Offset(x - f.width / 2, y - f.height / 2);
    s.paint(canvas, pos);
    f.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant VaultFieldPainter oldDelegate) => true;
}

/// Full-screen overlay for parabolic flying boss bombs, slot explosions, and flying coins.
class SkyEffectsPainter extends CustomPainter {
  final GameController controller;
  final SpriteCache sprites;
  final BattleLayoutMetrics metrics;

  SkyEffectsPainter({
    required this.controller,
    required this.sprites,
    required this.metrics,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final b = controller.battle;
    if (b == null) return;

    // 1. Falling bombs with shrinking warning rings
    final bombImg = sprites.getBase(54);
    for (final a in b.fallingBombs) {
      final t = a.progress.clamp(0.0, 1.0);
      final start = metrics.arenaToScreen(a.startX, a.startY - GameConstants.topBarHeight);
      final dest = metrics.slotCenter(a.slotIndex);
      final x = start.dx + (dest.dx - start.dx) * t + 55.0 * math.sin(t * math.pi);
      final y = start.dy + (dest.dy - start.dy) * t * t - 90.0 * math.sin(t * math.pi);

      canvas.drawCircle(
        dest,
        math.max(6.0, 31.0 - 14.0 * t),
        Paint()
          ..color = const Color(0xFFFF9326)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );

      if (bombImg != null) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(t * math.pi * 2.0);
        canvas.drawCircle(
          Offset.zero,
          24,
          Paint()
            ..color = const Color(0x66FF4000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
        );
        canvas.drawImageRect(
          bombImg,
          Rect.fromLTWH(0, 0, bombImg.width.toDouble(), bombImg.height.toDouble()),
          const Rect.fromLTWH(-25, -25, 50, 50),
          Paint()..filterQuality = FilterQuality.medium,
        );
        canvas.restore();
      }
    }

    // 2. Slot explosion bursts
    for (final burst in b.slotBursts) {
      final u = (burst.elapsed / burst.duration).clamp(0.0, 1.0);
      final center = metrics.slotCenter(burst.slotIndex);
      final r = 12.0 + 48.0 * math.sin(u * math.pi * 0.85);
      final alpha = (1.0 - u).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              const Color(0xFFFFF394).withValues(alpha: alpha * 0.9),
              const Color(0xFFFF6900).withValues(alpha: alpha * 0.6),
              Colors.transparent,
            ],
            stops: const [0.0, 0.25, 0.58, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    // 3. Flying collected coins arcing toward top-left wallet pill
    final coinImg = sprites.getBase(51);
    final dest = metrics.walletCenter;
    for (final c in b.flyingCoins) {
      final u = (c.elapsed / c.duration).clamp(0.0, 1.0);
      final inv = 1.0 - u;
      final start = metrics.arenaToScreen(c.startX, c.startY - GameConstants.topBarHeight);
      final ctrlX = start.dx + (dest.dx - start.dx) * 0.35 + math.sin(c.id * 3.8) * 38.0;
      final ctrlY = start.dy + (dest.dy - start.dy) * 0.42 - 28.0;
      final x = inv * inv * start.dx + 2 * inv * u * ctrlX + u * u * dest.dx;
      final y = inv * inv * start.dy + 2 * inv * u * ctrlY + u * u * dest.dy;
      final sz = 24.0 * (0.75 + 0.35 * math.sin(u * math.pi));

      if (coinImg != null) {
        canvas.drawImageRect(
          coinImg,
          Rect.fromLTWH(0, 0, coinImg.width.toDouble(), coinImg.height.toDouble()),
          Rect.fromCenter(center: Offset(x, y), width: sz, height: sz),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SkyEffectsPainter oldDelegate) => true;
}
