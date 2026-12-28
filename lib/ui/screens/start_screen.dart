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
    final reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Container(
      color: const Color(0xFF190A2B),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 2:3 Splash hero artwork with subtle Ken Burns camera drift
          AnimatedBuilder(
            animation: _bgCtrl,
            builder: (context, child) {
              final t = reducedMotion ? 0.0 : Curves.easeInOut.transform(_bgCtrl.value);
              return Positioned(
                top: 120 - t * 14,
                left: -12 * t,
                right: -12 * t,
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: child,
                ),
              );
            },
            child: Image.asset(
              GameConstants.artPaths[65],
              fit: BoxFit.cover,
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
                    Color(0xFF1B0936),
                    Color(0xEE26104E),
                    Color(0x0026104E),
                    Color(0x00190A2B),
                    Color(0xF5190A2B),
                    Color(0xFF11071E),
                  ],
                  stops: [0.0, 0.13, 0.24, 0.72, 0.83, 1.0],
                ),
              ),
            ),
          ),

          // Rising glowing embers
          const AmbientEmbersOverlay(),

          // Breathing Game Logo (63_logo)
          Positioned(
            top: 24,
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
                  width: 332,
                  height: 214,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),

          // Bottom primary CTA
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FireButton(
                  label: 'PLAY',
                  width: 290,
                  height: 68,
                  fontSize: 26,
                  borderRadius: 24,
                  shimmer: true,
                  onTap: widget.controller.enterLobbyFromStart,
                ),
                const SizedBox(height: 16),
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
