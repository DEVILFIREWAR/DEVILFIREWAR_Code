import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../widgets/game_ui.dart';

class LobbyScreen extends StatefulWidget {
  final GameController controller;
  const LobbyScreen({super.key, required this.controller});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen>
    with TickerProviderStateMixin {
  late final AnimationController _heroCtrl;
  late final AnimationController _haloCtrl;
  late final AnimationController _logoCtrl;

  @override
  void initState() {
    super.initState();
    _heroCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
    _haloCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _heroCtrl.dispose();
    _haloCtrl.dispose();
    _logoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final mq = MediaQuery.maybeOf(context);
    final reducedMotion = mq?.disableAnimations ?? false;
    final padding = mq?.padding ?? EdgeInsets.zero;
    final viewH = mq?.size.height ?? GameConstants.logicalHeight;
    final usableH = viewH - padding.top - padding.bottom;
    final compact = usableH < 810;

    final topBarContentH = compact ? 64.0 : 70.0;
    final bannerH = compact ? 76.0 : 88.0;
    final bannerW = bannerH * (306.0 / 90.0);
    final defendBtnH = compact ? 60.0 : 66.0;
    final navIconSize = compact ? 46.0 : 52.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Citadel Lobby Background (66_lobby) - full bleed edge-to-edge
        Image.asset(
          GameConstants.artPaths[66],
          fit: BoxFit.cover,
        ),

        // Ambient Embers
        const AmbientEmbersOverlay(),

        // Responsive Vertical Shell
        Column(
          children: [
            // Top HUD Bar (gradient extends seamlessly behind status bar / notch)
            Container(
              padding: EdgeInsets.only(top: padding.top),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xF5140924), Color(0xBD2A103B)],
                ),
                border: Border(
                  bottom: BorderSide(color: Color(0xFFD39350), width: 2),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SizedBox(
                    height: topBarContentH,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Avatar & Player Name
                          GestureDetector(
                            onTap: c.openProfile,
                            behavior: HitTestBehavior.opaque,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 162),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFF28113A),
                                      border: Border.all(
                                        color: GamePalette.borderGold,
                                        width: 2,
                                      ),
                                    ),
                                    child: ClipOval(
                                      child: Image.asset(
                                        GameConstants.artPaths[c.profile.avatar],
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      c.profile.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: GamePalette.textCream,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        shadows: [
                                          Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Coin Wallet
                          CoinPill(gold: c.profile.gold, onTap: c.openRecords),

                          // Settings Gear
                          GestureDetector(
                            onTap: c.openSettings,
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Image.asset(
                                GameConstants.artPaths[49],
                                width: 42,
                                height: 42,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Middle Flexible Stage: Logo, Left/Right Icon Shortcuts, Floating Hero + Halo
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stageH = constraints.maxHeight;
                      final logoH = (stageH * 0.25).clamp(96.0, 144.0);
                      final logoW = logoH * (244.0 / 144.0);
                      final heroBoxH = (stageH * 0.50).clamp(176.0, 268.0);
                      final heroScale = heroBoxH / 268.0;
                      final shortcutTop = (logoH + (stageH * 0.03)).clamp(104.0, 168.0);
                      final shortcutIconSize = stageH < 440 ? 48.0 : 56.0;

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Breathing Logo
                          Positioned(
                            top: (stageH * 0.02).clamp(6.0, 14.0),
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _logoCtrl,
                                builder: (context, child) {
                                  final t = reducedMotion
                                      ? 0.0
                                      : Curves.easeInOut.transform(_logoCtrl.value);
                                  return Transform.translate(
                                    offset: Offset(0, t * 5.0),
                                    child: child,
                                  );
                                },
                                child: Image.asset(
                                  GameConstants.artPaths[63],
                                  width: logoW,
                                  height: logoH,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),

                          // Central Floating Hero + Expanding Runic Halo
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: -14 * heroScale,
                            height: heroBoxH,
                            child: IgnorePointer(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (!reducedMotion)
                                    AnimatedBuilder(
                                      animation: _haloCtrl,
                                      builder: (context, _) {
                                        return Positioned(
                                          top: 186 * heroScale,
                                          child: CustomPaint(
                                            size: Size(290 * heroScale, 94 * heroScale),
                                            painter: _CircularRipplePainter(_haloCtrl.value),
                                          ),
                                        );
                                      },
                                    ),
                                  AnimatedBuilder(
                                    animation: _heroCtrl,
                                    builder: (context, child) {
                                      final t = reducedMotion
                                          ? 0.5
                                          : Curves.easeInOut.transform(_heroCtrl.value);
                                      final dy = -11.0 * heroScale * t;
                                      final angle = (-2.0 + 4.0 * t) * math.pi / 180.0;
                                      final scale = 1.0 + 0.04 * t;
                                      return Transform.translate(
                                        offset: Offset(0, dy),
                                        child: Transform.rotate(
                                          angle: angle,
                                          child: Transform.scale(
                                            scale: scale,
                                            child: child,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Image.asset(
                                      GameConstants.artPaths[61],
                                      width: 263 * heroScale,
                                      height: 260 * heroScale,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Left & Right Lobby Icon Shortcuts
                          Positioned(
                            top: shortcutTop,
                            left: 12,
                            right: 12,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  children: [
                                    _LobbyIconBtn(
                                      artIndex: 45,
                                      label: 'Daily',
                                      size: shortcutIconSize,
                                      badge: !c.dailyClaimedToday,
                                      onTap: c.openDaily,
                                    ),
                                    SizedBox(height: stageH < 440 ? 10 : 14),
                                    _LobbyIconBtn(
                                      artIndex: 46,
                                      label: 'Wheel',
                                      size: shortcutIconSize,
                                      badge: c.wheelFreeCooldownRemainingSec == 0 ||
                                          c.profile.pendingWheelIndex != null,
                                      onTap: c.openWheel,
                                    ),
                                  ],
                                ),
                                Column(
                                  children: [
                                    _LobbyIconBtn(
                                      artIndex: 50,
                                      label: 'Help',
                                      size: shortcutIconSize,
                                      onTap: c.openHelp,
                                    ),
                                    SizedBox(height: stageH < 440 ? 10 : 14),
                                    _LobbyIconBtn(
                                      artIndex: 52,
                                      label: 'Trials',
                                      size: shortcutIconSize,
                                      onTap: c.openTrials,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            // Bottom Challenge Zone (gradient extends seamlessly into bottom safe area)
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(top: compact ? 8 : 14, bottom: padding.bottom + 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x0018091F),
                    Color(0xF518091F),
                    Color(0xFF14071B),
                  ],
                  stops: [0.0, 0.25, 1.0],
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Era Decorative Banner (64_banner)
                      SizedBox(
                        width: bannerW,
                        height: bannerH,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.asset(
                              GameConstants.artPaths[64],
                              width: bannerW,
                              height: bannerH,
                              fit: BoxFit.fill,
                            ),
                            Padding(
                              padding: EdgeInsets.only(top: compact ? 8 : 10),
                              child: Text(
                                c.currentEraTitle,
                                style: TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: compact ? 20 : 22,
                                  fontWeight: FontWeight.w900,
                                  color: GamePalette.textGold,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0xFF420810),
                                      offset: Offset(0, 2),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Text(
                        'WAVE ${c.profile.wave}   /   ${c.currentWaveMode.label.toUpperCase()}',
                        style: const TextStyle(
                          color: Color(0xFFFFE895),
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.6,
                          shadows: [
                            Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 4),
                          ],
                        ),
                      ),

                      SizedBox(height: compact ? 8 : 10),

                      FireButton(
                        label: 'DEFEND',
                        width: 290,
                        height: defendBtnH,
                        fontSize: compact ? 24 : 26,
                        borderRadius: 24,
                        shimmer: true,
                        onTap: c.startBattle,
                      ),

                      SizedBox(height: compact ? 8 : 12),

                      // Bottom Navigation: Shop, Collection, Records
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _LobbyIconBtn(
                              artIndex: 48,
                              label: 'Shop',
                              size: navIconSize,
                              onTap: c.openShop,
                            ),
                            _LobbyIconBtn(
                              artIndex: 47,
                              label: 'Collection',
                              size: navIconSize,
                              onTap: () => c.openCollection(tab: 0),
                            ),
                            _LobbyIconBtn(
                              artIndex: 51,
                              label: 'Records',
                              size: navIconSize,
                              onTap: c.openRecords,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LobbyIconBtn extends StatelessWidget {
  final int artIndex;
  final String label;
  final VoidCallback onTap;
  final double size;
  final bool badge;

  const _LobbyIconBtn({
    required this.artIndex,
    required this.label,
    required this.onTap,
    this.size = 56,
    this.badge = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 84,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x88160516),
                        offset: Offset(0, 4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    GameConstants.artPaths[artIndex],
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                  ),
                ),
                if (badge)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF382E),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFFE58A), width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: GamePalette.textCream,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                shadows: [
                  Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularRipplePainter extends CustomPainter {
  final double progress;
  const _CircularRipplePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Draw two staggered smooth elliptical perspective ripples (true mathematical oval)
    for (int i = 0; i < 2; i++) {
      final raw = (progress + i * 0.5) % 1.0;
      final t = Curves.easeOut.transform(raw);
      final opacity = (1.0 - t).clamp(0.0, 1.0);
      final rx = size.width * (0.24 + 0.25 * t);
      final ry = size.height * (0.22 + 0.25 * t);
      final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);

      // Warm outer molten-orange halo glow
      canvas.drawOval(
        rect,
        Paint()
          ..color = const Color(0xFFFF5C22).withValues(alpha: opacity * 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0 * (1.0 - t * 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );

      // Crisp golden inner ripple ring
      canvas.drawOval(
        rect,
        Paint()
          ..color = const Color(0xFFFFD875).withValues(alpha: opacity * 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * (1.0 - t * 0.35),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircularRipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
