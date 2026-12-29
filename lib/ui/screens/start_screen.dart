import 'package:material_ui/material_ui.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../widgets/game_ui.dart';

class StartScreen extends StatefulWidget {
  final GameController controller;
  const StartScreen({super.key, required this.controller});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen>
    with TickerProviderStateMixin {
  late final AnimationController _bgCtrl;
  late final AnimationController _logoCtrl;

  @override
  void initState() {
    super.initState();
    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);
    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bgCtrl.dispose();
    _logoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    final reducedMotion = mq?.disableAnimations ?? false;
    final padding = mq?.padding ?? EdgeInsets.zero;
    final viewH = mq?.size.height ?? GameConstants.logicalHeight;
    final usableH = viewH - padding.top - padding.bottom;
    final compact = usableH < 790;
    final logoHeight = (usableH * 0.23).clamp(150.0, 214.0);
    final logoWidth = logoHeight * (332.0 / 214.0);

    return Container(
      color: const Color(0xFF190A2B),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed Splash hero artwork with subtle Ken Burns camera drift
          ClipRect(
            child: AnimatedBuilder(
              animation: _bgCtrl,
              builder: (context, child) {
                final t = reducedMotion ? 0.0 : Curves.easeInOut.transform(_bgCtrl.value);
                return Transform.translate(
                  offset: Offset(0, -10.0 * t),
                  child: Transform.scale(
                    scale: 1.04 + 0.03 * t,
                    child: child,
                  ),
                );
              },
              child: Image.asset(
                GameConstants.artPaths[65],
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.1),
              ),
            ),
          ),

          // Top & bottom atmospheric vignette transition
          IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xEE1B0936),
                    Color(0xB826104E),
                    Color(0x0026104E),
                    Color(0x00190A2B),
                    Color(0xE8190A2B),
                    Color(0xFF11071E),
                  ],
                  stops: [0.0, 0.14, 0.28, 0.70, 0.85, 1.0],
                ),
              ),
            ),
          ),

          // Rising glowing embers
          const AmbientEmbersOverlay(),

          // Breathing Game Logo (63_logo)
          Positioned(
            top: padding.top + (compact ? 10 : 22),
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _logoCtrl,
                builder: (context, child) {
                  final t = reducedMotion ? 0.0 : Curves.easeInOut.transform(_logoCtrl.value);
                  return Transform.translate(
                    offset: Offset(0, t * 6.0),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Color.fromRGBO(255, 134, 44, 0.18 + t * 0.2),
                            blurRadius: 42,
                            spreadRadius: -14,
                          ),
                        ],
                      ),
                      child: child,
                    ),
                  );
                },
                child: Image.asset(
                  GameConstants.artPaths[63],
                  width: logoWidth,
                  height: logoHeight,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),

          // Bottom primary CTA
          Positioned(
            left: 0,
            right: 0,
            bottom: padding.bottom + (compact ? 26 : 44),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FireButton(
                  label: 'PLAY',
                  width: 290,
                  height: compact ? 62 : 68,
                  fontSize: compact ? 24 : 26,
                  borderRadius: 24,
                  shimmer: true,
                  onTap: widget.controller.enterLobbyFromStart,
                ),
                const SizedBox(height: 14),
                const Text(
                  'DEVIL FIRE WAR   /   OFFLINE EDITION',
                  style: TextStyle(
                    color: GamePalette.textSubtle,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    shadows: [
                      Shadow(color: Colors.black, blurRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
