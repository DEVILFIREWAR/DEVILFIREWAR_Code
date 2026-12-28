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
    final reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Citadel Lobby Background (66_lobby)
        Image.asset(
          GameConstants.artPaths[66],
          fit: BoxFit.cover,
        ),

        // Ambient Embers
        const AmbientEmbersOverlay(),

        // Top HUD Bar
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 74,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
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

        // Breathing Logo (y=86, h=142)
        Positioned(
          top: 86,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _logoCtrl,
              builder: (context, child) {
                final t = reducedMotion ? 0.0 : Curves.easeInOut.transform(_logoCtrl.value);
                return Transform.translate(
                  offset: Offset(0, t * 5.0),
                  child: child,
                );
              },
              child: Image.asset(
                GameConstants.artPaths[63],
                width: 244,
                height: 144,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),

        // Left & Right Lobby Icon Shortcuts (y=244)
        Positioned(
          top: 244,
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
                    badge: !c.dailyClaimedToday,
                    onTap: c.openDaily,
                  ),
                  const SizedBox(height: 14),
                  _LobbyIconBtn(
                    artIndex: 46,
                    label: 'Wheel',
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
                    onTap: c.openHelp,
                  ),
                  const SizedBox(height: 14),
                  _LobbyIconBtn(
                    artIndex: 52,
                    label: 'Trials',
                    onTap: c.openTrials,
                  ),
                ],
              ),
            ],
          ),
        ),

        // Central Floating Hero + Expanding Runic Halo (y=382)
        Positioned(
          top: 382,
          left: 0,
          right: 0,
          height: 268,
          child: IgnorePointer(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Expanding circular perspective ripple rings beneath hero's feet
                if (!reducedMotion)
                  AnimatedBuilder(
                    animation: _haloCtrl,
                    builder: (context, _) {
                      return Positioned(
                        top: 186,
                        child: CustomPaint(
                          size: const Size(290, 94),
                          painter: _CircularRipplePainter(_haloCtrl.value),
                        ),
                      );
                    },
                  ),

                // Floating & breathing Imp Hero (61_hero)
                AnimatedBuilder(
                  animation: _heroCtrl,
                  builder: (context, child) {
                    final t = reducedMotion ? 0.5 : Curves.easeInOut.transform(_heroCtrl.value);
                    final dy = -11.0 * t;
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
                    width: 263,
                    height: 260,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Bottom Challenge Zone (height 294)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 296,
          child: Container(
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Era Decorative Banner (64_banner)
                SizedBox(
                  width: 306,
                  height: 90,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Image.asset(
                        GameConstants.artPaths[64],
                        width: 306,
                        height: 90,
                        fit: BoxFit.fill,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          c.currentEraTitle,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: GamePalette.textGold,
                            shadows: [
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

                const SizedBox(height: 10),

                FireButton(
                  label: 'DEFEND',
                  width: 290,
                  height: 68,
                  fontSize: 26,
                  borderRadius: 24,
                  shimmer: true,
                  onTap: c.startBattle,
                ),

                const SizedBox(height: 12),

                // Bottom Navigation: Shop, Collection, Records
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _LobbyIconBtn(
                        artIndex: 48,
                        label: 'Shop',
                        size: 52,
                        onTap: c.openShop,
                      ),
                      _LobbyIconBtn(
                        artIndex: 47,
                        label: 'Collection',
                        size: 52,
                        onTap: () => c.openCollection(tab: 0),
                      ),
                      _LobbyIconBtn(
                        artIndex: 51,
                        label: 'Records',
                        size: 52,
                        onTap: c.openRecords,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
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
