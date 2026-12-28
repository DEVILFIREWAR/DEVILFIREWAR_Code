import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../game/battle_models.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../../game/sprite_cache.dart';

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
    canvas.save();
    canvas.scale(sx, sy);

    // 1. Arena background (67_field) + Era atmospheric tint
    _drawBase(canvas, 67, 215, 251, 502, 502);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 430, 502),
      Paint()..color = GameConstants.ageTints[controller.currentAgeIndex],
    );

    // 2. Five defense lanes with empty-lane red danger pulse & selected highlight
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
      canvas.drawRect(Rect.fromLTWH(lx - 42, 30, 84, 402), Paint()..color = laneColor);

      // Lane dashed dividers
      if (lane < 4) {
        final divPaint = Paint()..color = const Color(0x55FFCB98);
        for (double y = 40; y < 427; y += 17) {
          canvas.drawRect(Rect.fromLTWH(lx + 42, y, 1.5, 8), divPaint);
        }
      }

      if (isDanger) {
        _drawOutlinedText(canvas, '!', lx, 420, const Color(0xFFFFB54A), 24);
      }
    }

    // 3. Ground coin drops
    _drawCoinDrops(canvas, b);

    // 4. Alive enemies + dying enemies
    final renderList = <EnemyEntity>[
      ...b.enemies.where((m) => m.hp > 0),
      ...b.dying,
    ]..sort((a, c) => a.y.compareTo(c.y));
    for (final m in renderList) {
      _drawEnemy(canvas, m, b);
    }

    // 5. Impact sparks
    for (final q in b.sparks) {
      canvas.drawRect(
        Rect.fromLTWH(q.x, q.y, 3.2, 3.2),
        Paint()..color = Color(q.colorValue),
      );
    }

    // 6. Wall battlements (5 segments) + Lane numbers + Guardian Hero
    final shakeY = b.wallShake * 20.0;
    for (int lane = 0; lane < 5; lane++) {
      final lx = GameConstants.laneX(lane);
      _drawBase(canvas, 62, lx, 463 + shakeY, 90, 58);
      _drawOutlinedText(canvas, '${lane + 1}', lx, 478, const Color(0xFFFFE7B0), 14);
    }
    _drawBase(canvas, 61, 215, 446 + shakeY * 0.4, 56, 56);

    // 7. Weapon projectiles & counter-thrown bombs
    for (final o in b.shots) {
      _drawProjectile(canvas, o, b);
    }

    // 8. Bomb explosion shockwave rings
    for (final ring in b.blasts) {
      final radius = (0.4 - ring.remaining) * 125.0;
      canvas.drawCircle(
        Offset(ring.x, ring.y),
        math.max(2.0, radius),
        Paint()
          ..color = const Color(0xFFFFBC40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, 8.0 * ring.remaining),
      );
    }

    // 9. Floating damage & coin pickup numbers
    for (final fx in b.fx) {
      if (fx.isCoin) {
        _drawBase(canvas, 51, fx.x - 22, fx.y + 26 * fx.remaining - 6, 20, 20);
      }
      _drawOutlinedText(
        canvas,
        fx.text,
        fx.x,
        fx.y - 14 + 30 * fx.remaining,
        fx.isCoin ? const Color(0xFFFFDC55) : Colors.white,
        16,
      );
    }

    // 10. Top translucent battle wave status bar (height 30)
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 430, 30),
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
    _drawOutlinedText(canvas, hudText, 215, 21, const Color(0xFFFFE88F), 15);

    canvas.restore();
  }

  void _drawCoinDrops(Canvas canvas, BattleState b) {
    final coinImg = sprites.getBase(51);
    for (final a in b.drops) {
      final u = ((b.time - a.spawnedAt) / 0.37).clamp(0.0, 1.0);
      final x = a.fromX + (a.targetX - a.fromX) * u;
      final y = a.fromY + (a.targetY - a.fromY) * u - 37.0 * math.sin(u * math.pi);
      a.currentX = x;
      a.currentY = y;

      final pulse = math.sin(b.time * 3.0 + a.phase);
      final r = 10.0 + pulse;

      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y + 8), width: 20, height: 8),
        Paint()..color = const Color(0xBB1A091A),
      );
      if (coinImg != null) {
        _drawImageRect(
          canvas,
          coinImg,
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: 20),
        );
      } else {
        canvas.drawCircle(Offset(x, y), 9, Paint()..color = const Color(0xFFFFD54F));
      }
      if (pulse > 0.90) {
        final glint = Paint()..color = const Color(0xFFFFF9AC);
        canvas.drawRect(Rect.fromLTWH(x + 4, y - 12, 1.8, 10), glint);
        canvas.drawRect(Rect.fromLTWH(x, y - 8, 10, 1.8), glint);
      }
    }
  }

  void _drawEnemy(Canvas canvas, EnemyEntity m, BattleState b) {
    final s = m.size;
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

    final dy = m.fade > 0
        ? (1.0 - fade) * 24.0
        : isAir
            ? math.sin(t * 0.87) * 7.0
            : -math.sin(t).abs() * 3.0;
    final x = m.x + math.sin(t) * (isAir ? 4.0 : 2.0);
    final y = m.y + dy + contact * 12.0 - wind * 12.0 - flashAmt * 6.0;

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
        center: Offset(m.x, m.y + s * 0.43),
        width: s * (0.74 + dy * 0.006),
        height: s * 0.17,
      ),
      Paint()..color = const Color(0x88090216),
    );

    // Boss elemental aura ring
    if (isBoss) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, m.y + s * 0.40),
          width: s * (0.96 + wind * 0.44),
          height: s * 0.23,
        ),
        Paint()
          ..color = GameConstants.bossAuraColors[(m.id - 40).clamp(0, 4)]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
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
      _drawBase(canvas, 54, 32, -14 - wind * 38, 26 + 7 * wind, 26 + 7 * wind, angle: wind);
    }

    // Stuck weapons attached to enemy body
    for (final st in m.stuck) {
      _drawBase(canvas, st.artIndex, st.offsetX, s * 0.18, 29, 29, angle: st.offsetX / 45.0 - 0.76);
    }

    canvas.restore();
    if (fade < 1.0) {
      canvas.restore();
    }
    canvas.restore();

    // Enemy HP bar
    if (m.fade <= 0) {
      final barY = math.max(32.0, y - s * 0.51 - 6.0);
      final ratio = (m.hp / m.maxHp).clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - s / 2, barY, s, 6.5),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF230B17),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - s / 2 + 0.5, barY + 0.5, math.max(0.0, (s - 1) * ratio), 5.5),
          const Radius.circular(3),
        ),
        Paint()..color = isBoss ? const Color(0xFFFFA028) : const Color(0xFFF94245),
      );
    }
  }

  void _drawProjectile(Canvas canvas, ProjectileEntity o, BattleState b) {
    if (o.isBomb) {
      final t = o.bombProgress;
      final targetY = b.enemies.isNotEmpty ? b.enemies.first.y : 95.0;
      final px = o.x + (215.0 - o.x) * t;
      final py = 457.0 + (targetY - 457.0) * t - 105.0 * math.sin(t * math.pi);
      _drawBase(canvas, 54, px, py, 38, 38, angle: t * 7.0);
      return;
    }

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
      ..moveTo(o.x - 5.5, o.y)
      ..lineTo(o.x + 5.5, o.y)
      ..lineTo(o.x + arc * 6.0, o.y + 59.0)
      ..close();
    canvas.drawPath(
      trail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [col, col.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(o.x - 8, o.y, 16, 61)),
    );

    if (isAxe) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(o.x, o.y), radius: 19),
        rot - 2.0,
        2.0,
        false,
        Paint()
          ..color = col.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }

    // Soft aura glow behind weapon projectile
    canvas.drawCircle(
      Offset(o.x, o.y),
      18,
      Paint()
        ..color = col.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    final sz = 36.0 + arc * 10.0;
    _drawBase(canvas, o.tier - 1, o.x, o.y, sz, sz, angle: rot);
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
    canvas.save();
    canvas.scale(sx, sy);

    // Arena ground + Era tint
    final field = sprites.getBase(67);
    if (field != null) {
      canvas.drawImageRect(
        field,
        Rect.fromLTWH(0, 0, field.width.toDouble(), field.height.toDouble()),
        const Rect.fromLTWH(-36, 0, 502, 502),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 430, 502),
      Paint()..color = GameConstants.ageTints[controller.currentAgeIndex],
    );

    final chestImg = sprites.getBase(55);
    final coinPileImg = sprites.getBase(58);

    // 24 identical unmarked chests (no color hints, no key clues!)
    for (final z in v.chests) {
      final dtMs = z.wrongShakeElapsed * 1000.0;
      final shake = dtMs < 270.0
          ? math.sin(dtMs * 0.088) * 5.0 * (1.0 - dtMs / 270.0)
          : 0.0;
      canvas.save();
      canvas.translate(z.x + shake, z.y);

      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 21), width: 58, height: 16),
        Paint()..color = const Color(0xA613051F),
      );

      if (z.opened) {
        if (coinPileImg != null) {
          canvas.drawImageRect(
            coinPileImg,
            Rect.fromLTWH(0, 0, coinPileImg.width.toDouble(), coinPileImg.height.toDouble()),
            const Rect.fromLTWH(-23, -23, 46, 38),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
        _paintText(canvas, '+${z.value}', 0, 26);
      } else {
        canvas.rotate(z.angle);
        if (chestImg != null) {
          canvas.drawImageRect(
            chestImg,
            Rect.fromLTWH(0, 0, chestImg.width.toDouble(), chestImg.height.toDouble()),
            const Rect.fromLTWH(-31, -31, 62, 62),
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
        final lx = GameConstants.laneX(lane);
        canvas.drawImageRect(
          wallImg,
          Rect.fromLTWH(0, 0, wallImg.width.toDouble(), wallImg.height.toDouble()),
          Rect.fromLTWH(lx - 45, 434, 90, 58),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
    }
    final heroImg = sprites.getBase(61);
    if (heroImg != null) {
      canvas.drawImageRect(
        heroImg,
        Rect.fromLTWH(0, 0, heroImg.width.toDouble(), heroImg.height.toDouble()),
        const Rect.fromLTWH(187, 418, 56, 56),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    canvas.restore();
  }

  void _paintText(Canvas canvas, String txt, double x, double y) {
    final s = TextPainter(
      text: TextSpan(
        text: txt,
        style: TextStyle(
          fontSize: 15,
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
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: Color(0xFFFFE18A),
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

/// Full-canvas 430x932 overlay for parabolic flying boss bombs, slot explosions, and flying coins.
class SkyEffectsPainter extends CustomPainter {
  final GameController controller;
  final SpriteCache sprites;

  SkyEffectsPainter({required this.controller, required this.sprites});

  @override
  void paint(Canvas canvas, Size size) {
    final b = controller.battle;
    if (b == null) return;

    final sx = size.width / GameConstants.logicalWidth;
    final sy = size.height / GameConstants.logicalHeight;
    canvas.save();
    canvas.scale(sx, sy);

    // 1. Falling bombs with shrinking warning rings
    final bombImg = sprites.getBase(54);
    for (final a in b.fallingBombs) {
      final t = a.progress.clamp(0.0, 1.0);
      final x = a.startX + (a.destX - a.startX) * t + 55.0 * math.sin(t * math.pi);
      final y = a.startY + (a.destY - a.startY) * t * t - 90.0 * math.sin(t * math.pi);

      canvas.drawCircle(
        Offset(a.destX, a.destY),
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
      final cx = burst.slotIndex < 5
          ? GameConstants.laneX(burst.slotIndex)
          : 154.0 + ((burst.slotIndex - 5) % 3) * 61.0;
      final cy = burst.slotIndex < 5
          ? 627.0
          : 694.0 + ((burst.slotIndex - 5) ~/ 3) * 61.0;
      final r = 12.0 + 48.0 * math.sin(u * math.pi * 0.85);
      final alpha = (1.0 - u).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(cx, cy),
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
          ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
      );
    }

    // 3. Flying collected coins arcing toward top-left wallet pill
    final coinImg = sprites.getBase(51);
    for (final c in b.flyingCoins) {
      final u = (c.elapsed / c.duration).clamp(0.0, 1.0);
      final inv = 1.0 - u;
      // Quadratic bezier to wallet (~64, 31)
      const destX = 64.0;
      const destY = 31.0;
      final x = inv * inv * c.startX + 2 * inv * u * c.ctrlX + u * u * destX;
      final y = inv * inv * c.startY + 2 * inv * u * c.ctrlY + u * u * destY;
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

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SkyEffectsPainter oldDelegate) => true;
}
