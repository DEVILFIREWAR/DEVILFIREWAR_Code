import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'game/game_constants.dart';
import 'game/game_controller.dart';
import 'game/sprite_cache.dart';
import 'ui/modals/game_modals.dart';
import 'ui/screens/battle_screen.dart';
import 'ui/screens/lobby_screen.dart';
import 'ui/screens/start_screen.dart';
import 'ui/widgets/game_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const DevilFireWarApp());
}

class DevilFireWarApp extends StatelessWidget {
  final GameController? controller;
  final SpriteCache? spriteCache;

  const DevilFireWarApp({
    super.key,
    this.controller,
    this.spriteCache,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Devil Fire War',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D0716),
      ),
      home: GameShell(
        controller: controller,
        spriteCache: spriteCache,
      ),
    );
  }
}

class GameShell extends StatefulWidget {
  final GameController? controller;
  final SpriteCache? spriteCache;

  const GameShell({
    super.key,
    this.controller,
    this.spriteCache,
  });

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GameController _controller;
  late final SpriteCache _sprites;
  late final bool _ownsController;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  Timer? _uiClockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? GameController();
    _sprites = widget.spriteCache ?? SpriteCache();
    _controller.initialize();
    _sprites.preloadAll().then((_) {
      if (mounted) setState(() {});
    });

    _ticker = createTicker(_onTick)..start();
    // Refresh cooldown labels (Rift Wheel / Free Supply) once per second
    _uiClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          (_controller.activeModal == ModalKind.wheel ||
              _controller.activeModal == ModalKind.shop ||
              _controller.screen == AppScreen.lobby)) {
        setState(() {});
      }
    });
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    _controller.stepFrame(dt);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final paused = state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached;
    _controller.onAppLifecycleChanged(paused);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _uiClockTimer?.cancel();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0716),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 0.9,
            colors: [Color(0xFF3E1C3D), Color(0xFF0D0716)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: GameConstants.logicalWidth,
                height: GameConstants.logicalHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildActiveScreen(),
                          GameModalOverlay(controller: _controller),
                          Positioned(
                            top: 108,
                            left: 16,
                            right: 16,
                            child: GameToastBanner(
                              message: _controller.toastMessage,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveScreen() {
    switch (_controller.screen) {
      case AppScreen.start:
        return StartScreen(controller: _controller);
      case AppScreen.lobby:
        return LobbyScreen(controller: _controller);
      case AppScreen.battle:
      case AppScreen.vault:
        return BattleScreen(
          controller: _controller,
          sprites: _sprites,
        );
    }
  }
}
