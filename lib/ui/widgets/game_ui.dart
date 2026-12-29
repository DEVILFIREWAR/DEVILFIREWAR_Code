import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../game/game_constants.dart';

class GamePalette {
  static const Color bgDark = Color(0xFF14071F);
  static const Color bgSurface = Color(0xFF230F33);
  static const Color textCream = Color(0xFFFFF3D7);
  static const Color textGold = Color(0xFFFFDA80);
  static const Color textSubtle = Color(0xFFFFDFB3);
  static const Color borderGold = Color(0xFFFFCA66);
  static const Color borderCopper = Color(0xFFD8924C);
  static const Color borderPlum = Color(0xFF8C5372);
  static const Color warnOrange = Color(0xFFFFAC1D);
  static const Color dangerRed = Color(0xFFFF2D36);
  static const Color mergeGreen = Color(0xFF9BFF54);
}

/// Sculpted molten-gold & inferno-crimson primary action button with optional shimmer.
class FireButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final double? width;
  final double height;
  final double fontSize;
  final double borderRadius;
  final bool shimmer;
  final Widget? leading;

  const FireButton({
    super.key,
    required this.label,
    required this.onTap,
    this.width,
    this.height = 52,
    this.fontSize = 18,
    this.borderRadius = 16,
    this.shimmer = false,
    this.leading,
  });

  @override
  State<FireButton> createState() => _FireButtonState();
}

class _FireButtonState extends State<FireButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    if (widget.shimmer) _shimmerCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant FireButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shimmer && !_shimmerCtrl.isAnimating) {
      _shimmerCtrl.repeat();
    } else if (!widget.shimmer && _shimmerCtrl.isAnimating) {
      _shimmerCtrl.stop();
    }
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null;
    final reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Opacity(
          opacity: disabled ? 0.52 : 1.0,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFE16B),
                  Color(0xFFFF911A),
                  Color(0xFFE63F0B),
                  Color(0xFFA71604),
                ],
                stops: [0.0, 0.42, 0.60, 1.0],
              ),
              border: Border.all(
                color: const Color(0xFFFFE999),
                width: 2.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xFF721406),
                  offset: Offset(0, 4),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Color(0x70FF4208),
                  offset: Offset(0, 5),
                  blurRadius: 16,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius - 2),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Top specular highlight
                  Positioned(
                    top: 1.5,
                    left: 10,
                    right: 10,
                    height: widget.height * 0.34,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(widget.borderRadius),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.45),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (widget.shimmer && !reducedMotion && !disabled)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _shimmerCtrl,
                          builder: (context, _) {
                            final t = _shimmerCtrl.value;
                            if (t <= 0.55) return const SizedBox.shrink();
                            final sweep = Curves.easeInOut.transform(
                              (t - 0.55) / 0.45,
                            );
                            return CustomPaint(
                              painter: _ButtonShimmerPainter(sweep),
                            );
                          },
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.leading != null) ...[
                          widget.leading!,
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: widget.fontSize,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              shadows: const [
                                Shadow(
                                  color: Color(0xFF741406),
                                  offset: Offset(0, 2),
                                  blurRadius: 2,
                                ),
                                Shadow(
                                  color: Color(0xFF420802),
                                  offset: Offset(1, 0),
                                  blurRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonShimmerPainter extends CustomPainter {
  final double progress;
  const _ButtonShimmerPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final bandW = size.width * 0.30;
    const skew = -0.36;
    final extra = (size.height * skew.abs()) + bandW;
    final x = -extra + (size.width + extra * 2.0) * progress;

    canvas.save();
    canvas.translate(0, size.height * 0.5);
    canvas.skew(skew, 0);
    final rect = Rect.fromLTWH(x, -size.height, bandW, size.height * 2.0);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0x00FFFFFF),
          Color(0x28FFF6D6),
          Color(0x70FFFFFF),
          Color(0x28FFF6D6),
          Color(0x00FFFFFF),
        ],
        stops: [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ButtonShimmerPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Sculpted dark-royal obsidian & antique-gold button for secondary actions.
class ObsidianButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double? width;
  final double height;
  final double borderRadius;
  final Color borderColor;
  final EdgeInsetsGeometry padding;
  final bool glow;
  final Color? glowColor;

  const ObsidianButton({
    super.key,
    required this.child,
    required this.onTap,
    this.width,
    this.height = 48,
    this.borderRadius = 14,
    this.borderColor = const Color(0xFFEDAF64),
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    this.glow = false,
    this.glowColor,
  });

  @override
  State<ObsidianButton> createState() => _ObsidianButtonState();
}

class _ObsidianButtonState extends State<ObsidianButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null;
    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 85),
        child: Opacity(
          opacity: disabled ? 0.55 : 1.0,
          child: Container(
            width: widget.width,
            height: widget.height,
            padding: widget.padding,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF74528E),
                  Color(0xFF39214A),
                  Color(0xFF23102D),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
              border: Border.all(color: widget.borderColor, width: 2),
              boxShadow: [
                const BoxShadow(
                  color: Color(0xFF19071A),
                  offset: Offset(0, 3),
                  blurRadius: 0,
                ),
                if (widget.glow)
                  BoxShadow(
                    color: (widget.glowColor ?? GamePalette.warnOrange)
                        .withValues(alpha: 0.72),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Ornate dark-fantasy modal frame with fixed crimson-gold header and scrollable body.
class GameModalFrame extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onClose;

  const GameModalFrame({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    final pad = mq?.padding ?? EdgeInsets.zero;
    final keyboardBottom = mq?.viewInsets.bottom ?? 0.0;
    final viewW = mq?.size.width ?? GameConstants.logicalWidth;
    final viewH = mq?.size.height ?? GameConstants.logicalHeight;
    final bottomInset = math.max(pad.bottom, keyboardBottom);
    final maxW = math.min(388.0, math.max(260.0, viewW - 32.0));
    final maxH = math.min(558.0, math.max(240.0, viewH - pad.top - bottomInset - 32.0));

    return Material(
      color: const Color(0xB80B0217),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.fromLTRB(16, pad.top + 16, 16, bottomInset + 16),
          child: Center(
            child: Container(
              width: maxW,
              constraints: BoxConstraints(maxHeight: maxH),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF4B214E), Color(0xFF1F0E2E)],
              ),
              border: Border.all(color: GamePalette.borderGold, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xFF58202E),
                  spreadRadius: 3,
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Color(0xCC000000),
                  offset: Offset(0, 18),
                  blurRadius: 48,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Fixed Ornate Header
                  Container(
                    height: 58,
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage(GameConstants.uiPanelHeader),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 46),
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFE199),
                              shadows: [
                                Shadow(
                                  color: Color(0xFF4B0C18),
                                  offset: Offset(0, 2),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (onClose != null)
                          Positioned(
                            right: 6,
                            top: 5,
                            child: GestureDetector(
                              onTap: onClose,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                child: const Text(
                                  '×',
                                  style: TextStyle(
                                    color: Color(0xFFFFE5A8),
                                    fontSize: 30,
                                    fontWeight: FontWeight.bold,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(17),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

/// Top HUD coin pill with warm bronze-gold bevel.
class CoinPill extends StatelessWidget {
  final int gold;
  final VoidCallback? onTap;

  const CoinPill({super.key, required this.gold, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF160A24),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFC9894C), width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              offset: Offset(0, 2),
              blurRadius: 6,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(GameConstants.artPaths[51], width: 26, height: 26),
            const SizedBox(width: 6),
            Text(
              '$gold',
              style: const TextStyle(
                color: GamePalette.textGold,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painted animated Forge Anvil + Molten Billet + Swinging Hammer + Sparks.
class ForgeAnvilPainter extends CustomPainter {
  final bool locked;
  final int taps;
  final int totalStrikes;
  final double strikeElapsed;
  final ui.Image? weaponPreview;
  final ui.Image? hammerImage;

  const ForgeAnvilPainter({
    required this.locked,
    required this.taps,
    required this.totalStrikes,
    required this.strikeElapsed,
    this.weaponPreview,
    this.hammerImage,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 120.0;
    final sy = size.height / 89.0;
    canvas.save();
    canvas.scale(sx, sy);

    final heat = ((taps * 4) ~/ math.max(1, totalStrikes)).clamp(0, 3);
    final press = strikeElapsed < 0.38
        ? math.max(0.0, 1.0 - (strikeElapsed - 0.12).abs() / 0.19)
        : 0.0;

    // Furnace ember glow beneath anvil
    final glowPaint = Paint()
      ..color = Color.lerp(
        const Color(0x44FF5511),
        const Color(0xAAFF9922),
        heat / 3.0,
      )!
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawOval(const Rect.fromLTWH(16, 56, 86, 26), glowPaint);

    void poly(Color color, List<Offset> pts) {
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = color);
    }

    // Anvil pedestal & steel body
    poly(const Color(0xFF522230), const [
      Offset(16, 78), Offset(26, 66), Offset(86, 65), Offset(97, 78),
    ]);
    poly(const Color(0xFFEFAD5D), const [
      Offset(22, 73), Offset(32, 66), Offset(83, 66), Offset(90, 73),
    ]);
    poly(const Color(0xFF535068), const [
      Offset(25, 70), Offset(39, 58), Offset(33, 41),
      Offset(81, 41), Offset(73, 56), Offset(85, 70),
    ]);
    poly(const Color(0xFF25192F), const [
      Offset(34, 65), Offset(42, 50), Offset(76, 50),
      Offset(70, 59), Offset(74, 65),
    ]);
    poly(const Color(0xFFC9C2C6), const [
      Offset(4, 42), Offset(25, 39), Offset(87, 39),
      Offset(98, 46), Offset(81, 54), Offset(27, 54),
    ]);
    poly(const Color(0xFF514560), const [
      Offset(8, 45), Offset(96, 45), Offset(79, 54), Offset(26, 54),
    ]);

    if (locked) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'LOCKED',
          style: TextStyle(
            color: Color(0xFFFFD98A),
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, const Offset(22, 16));
    } else {
      final len = 12.0 + heat * 8.0;
      const billetColors = [
        Color(0xFF827A81),
        Color(0xFFCF5425),
        Color(0xFFFF8D2E),
        Color(0xFFFFED84),
      ];
      if (heat > 0) {
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(49, 36), width: len * 2.2, height: 18),
          Paint()
            ..color = billetColors[heat].withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
      poly(billetColors[heat], [
        Offset(48 - len, 41),
        Offset(47 - len, 33 + heat.toDouble()),
        Offset(49 + len, 31 + heat * 2.0),
        Offset(54 + len, 40),
      ]);

      if (heat == 3 && weaponPreview != null) {
        canvas.save();
        canvas.translate(48, 34);
        canvas.rotate(0.75);
        paintImage(
          canvas: canvas,
          rect: const Rect.fromLTWH(-22, -22, 44, 44),
          image: weaponPreview!,
          fit: BoxFit.contain,
        );
        canvas.restore();
      }

      if (hammerImage != null) {
        canvas.save();
        canvas.translate(102, 53);
        canvas.rotate(-0.68 * press - 1.48);
        paintImage(
          canvas: canvas,
          rect: const Rect.fromLTWH(-4, -47, 58, 58),
          image: hammerImage!,
          fit: BoxFit.contain,
        );
        canvas.restore();
      }

      if (strikeElapsed >= 0 && strikeElapsed < 0.34) {
        final u = strikeElapsed;
        for (int j = 0; j < 16; j++) {
          final a = j * 2.4;
          final r = 122.0 * u;
          final px = 49.0 + math.cos(a) * r;
          final py = 37.0 - math.sin(a).abs() * r + 165.0 * u * u;
          canvas.drawRect(
            Rect.fromLTWH(px, py, 2.5, 3.0),
            Paint()
              ..color = j.isEven
                  ? const Color(0xFFFFE765)
                  : const Color(0xFFFF6020),
          );
        }
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ForgeAnvilPainter oldDelegate) => true;
}

/// Custom painted ornate gemstone key icon for Treasure Hunt (Ruby, Frost, Jade, Master).
class GemKeyIcon extends StatelessWidget {
  final int keyIndex;
  final double width;
  final double height;

  const GemKeyIcon({
    super.key,
    required this.keyIndex,
    this.width = 58,
    this.height = 38,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _GemKeyPainter(keyIndex),
    );
  }
}

class _GemKeyPainter extends CustomPainter {
  final int keyIndex;
  _GemKeyPainter(this.keyIndex);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 70.0;
    final sy = size.height / 46.0;
    canvas.save();
    canvas.scale(sx, sy);
    canvas.translate(0, 5);

    final bladePath = Path()
      ..moveTo(26, 15)
      ..lineTo(65, 15)
      ..lineTo(65, 30)
      ..lineTo(58, 30)
      ..lineTo(58, 22)
      ..lineTo(53, 22)
      ..lineTo(53, 27)
      ..lineTo(47, 27)
      ..lineTo(47, 21)
      ..lineTo(26, 21)
      ..close();

    final bladeFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF3B24C), Color(0xFFAD611D)],
      ).createShader(const Rect.fromLTWH(26, 15, 40, 16));
    final stroke = Paint()
      ..color = const Color(0xFFFFE493)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(bladePath, bladeFill);
    canvas.drawPath(bladePath, stroke);

    final gemColor = GameConstants.keyColors[keyIndex.clamp(0, 3)];
    final gemPath = _buildGemHead(keyIndex);
    final gemPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.35),
        colors: [
          Color.lerp(gemColor, Colors.white, 0.45)!,
          gemColor,
          Color.lerp(gemColor, Colors.black, 0.25)!,
        ],
      ).createShader(const Rect.fromLTWH(2, 2, 34, 34));
    canvas.drawPath(gemPath, gemPaint);
    canvas.drawPath(gemPath, stroke);

    canvas.drawCircle(
      const Offset(19, 18),
      5.0,
      Paint()..color = const Color(0xFF481642),
    );
    canvas.drawCircle(const Offset(19, 18), 5.0, stroke);

    canvas.restore();
  }

  Path _buildGemHead(int idx) {
    final p = Path();
    if (idx == 0) {
      // Ruby diamond
      p.addPolygon(const [
        Offset(19, 4), Offset(32, 17), Offset(19, 30), Offset(6, 17),
      ], true);
    } else if (idx == 1) {
      // Frost circle
      p.addOval(Rect.fromCircle(center: const Offset(19, 17), radius: 12.5));
    } else if (idx == 2) {
      // Jade triangle
      p.addPolygon(const [
        Offset(18, 4), Offset(32, 28), Offset(4, 28),
      ], true);
    } else {
      // Master 5-point star
      p.addPolygon(const [
        Offset(18, 2), Offset(23, 12), Offset(35, 13), Offset(26, 21),
        Offset(28, 32), Offset(18, 26), Offset(8, 32), Offset(10, 21),
        Offset(1, 13), Offset(13, 12),
      ], true);
    }
    return p;
  }

  @override
  bool shouldRepaint(covariant _GemKeyPainter oldDelegate) =>
      oldDelegate.keyIndex != keyIndex;
}

/// Custom painted 8-wedge dark-fantasy Rift Wheel with metallic bezel bulbs & central gem.
class RiftWheelWidget extends StatelessWidget {
  final double turns;
  final List<int> sliceArtIndices;
  final List<String> sliceLabels;

  const RiftWheelWidget({
    super.key,
    required this.turns,
    required this.sliceArtIndices,
    required this.sliceLabels,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 264,
      height: 278,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 16,
            child: AnimatedRotation(
              turns: turns,
              duration: const Duration(milliseconds: 2600),
              curve: const Cubic(0.15, 0.65, 0.15, 1.0),
              child: SizedBox(
                width: 252,
                height: 252,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(252, 252),
                      painter: _WheelDiskPainter(),
                    ),
                    for (int i = 0; i < 8; i++)
                      Transform.rotate(
                        angle: i * math.pi / 4.0,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: SizedBox(
                              width: 58,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    GameConstants.artPaths[sliceArtIndices[i]],
                                    width: 34,
                                    height: 34,
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    sliceLabels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: GamePalette.textCream,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Center metallic hub
                    Container(
                      width: 66,
                      height: 66,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xFF9C2258), Color(0xFF470D28)],
                        ),
                        border: Border.all(
                          color: const Color(0xFFFFD166),
                          width: 4,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xAA000000),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Text(
                        '◆',
                        style: TextStyle(
                          color: Color(0xFFFFDD66),
                          fontSize: 30,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Fixed golden top pointer
          const Positioned(
            top: 0,
            child: Icon(
              Icons.arrow_drop_down_rounded,
              color: Color(0xFFFFDD66),
              size: 40,
              shadows: [
                Shadow(
                  color: Color(0xFF4A0A14),
                  offset: Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelDiskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2;
    final innerR = outerR - 10;

    // Outer molten-gold rim
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFFE58A),
            Color(0xFFD9781A),
            Color(0xFFFFE58A),
            Color(0xFFC25C10),
            Color(0xFFFFE58A),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: outerR)),
    );

    // 8 alternating velvet wedges centered at -90° + i*45°
    const sliceSweep = math.pi / 4.0;
    for (int i = 0; i < 8; i++) {
      final start = -math.pi / 2 - sliceSweep / 2 + i * sliceSweep;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: i.isEven
              ? const [Color(0xFFB33262), Color(0xFF6B183B)]
              : const [Color(0xFF5D3496), Color(0xFF2D1557)],
        ).createShader(Rect.fromCircle(center: center, radius: innerR));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: innerR),
        start,
        sliceSweep,
        true,
        paint,
      );
      // Golden divider line
      final edgeAngle = start;
      canvas.drawLine(
        center,
        center + Offset(math.cos(edgeAngle), math.sin(edgeAngle)) * innerR,
        Paint()
          ..color = const Color(0xAAFFD57E)
          ..strokeWidth = 1.5,
      );
    }

    // 16 bezel jewel studs
    for (int i = 0; i < 16; i++) {
      final a = i * math.pi / 8.0;
      final pos = center + Offset(math.cos(a), math.sin(a)) * (outerR - 5);
      canvas.drawCircle(
        pos,
        2.6,
        Paint()
          ..color = i.isEven
              ? const Color(0xFFFFF3B0)
              : const Color(0xFFFF7A29),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// GPU-friendly floating embers overlay for Start & Lobby screens.
class AmbientEmbersOverlay extends StatefulWidget {
  const AmbientEmbersOverlay({super.key});

  @override
  State<AmbientEmbersOverlay> createState() => _AmbientEmbersOverlayState();
}

class _AmbientEmbersOverlayState extends State<AmbientEmbersOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _EmbersPainter(_ctrl.value),
        ),
      ),
    );
  }
}

class _EmbersPainter extends CustomPainter {
  final double phase;
  _EmbersPainter(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle warm magma haze
    final haze = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.25),
        radius: 0.65,
        colors: [
          const Color(0x28FF6313),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, haze);

    for (int i = 0; i < 28; i++) {
      final speed = 1.0 + (i % 4) * 0.35;
      final t = (phase * speed + i * 0.137) % 1.0;
      final opacity = t < 0.2
          ? t / 0.2
          : (t > 0.68 ? (1.0 - t) / 0.32 : 1.0);
      final baseX = ((17 + i * 37) % 98) / 100.0 * size.width;
      final drift = (i.isEven ? 1.0 : -1.0) * (18.0 + (i % 7) * 8.0) * math.sin(t * math.pi * 1.4);
      final x = baseX + drift;
      final y = size.height * (0.92 - t * 0.88);
      final r = 1.8 + (i % 4) * 0.7;

      canvas.drawCircle(
        Offset(x, y),
        r * 2.4,
        Paint()
          ..color = const Color(0xFFFF5A00).withValues(alpha: opacity * 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = const Color(0xFFFFDC85).withValues(alpha: opacity * 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmbersPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Top toast banner for non-blocking gameplay tips.
class GameToastBanner extends StatelessWidget {
  final String? message;
  const GameToastBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 368),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xF2220F2B),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFC859), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0xAA000000),
                offset: Offset(0, 6),
                blurRadius: 16,
              ),
            ],
          ),
          child: Text(
            message!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFFDF89),
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
