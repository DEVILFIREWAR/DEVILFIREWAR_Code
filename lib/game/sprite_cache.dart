import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'game_constants.dart';

class SpriteCache {
  final Map<int, ui.Image> baseImages = <int, ui.Image>{};
  final Map<int, ui.Image> motionSheets = <int, ui.Image>{};
  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> preloadAll() async {
    if (_loaded) return;
    final futures = <Future<void>>[];

    for (int i = 0; i < GameConstants.artPaths.length; i++) {
      final index = i;
      final path = GameConstants.artPaths[i];
      futures.add(_loadOne(path).then((img) {
        if (img != null) baseImages[index] = img;
      }));
    }

    for (int i = 0; i < GameConstants.motionPaths.length; i++) {
      final index = i;
      final path = GameConstants.motionPaths[i];
      futures.add(_loadOne(path).then((img) {
        if (img != null) motionSheets[index] = img;
      }));
    }

    await Future.wait(futures);
    _loaded = true;
  }

  Future<ui.Image?> _loadOne(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (e) {
      debugPrint('Failed to load sprite $assetPath: $e');
      return null;
    }
  }

  ui.Image? getBase(int index) => baseImages[index];

  ui.Image? getMotionForEnemy(int enemyId) {
    final idx = enemyId - 20;
    if (idx < 0 || idx >= GameConstants.motionPaths.length) return null;
    return motionSheets[idx];
  }
}
