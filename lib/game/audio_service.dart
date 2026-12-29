import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../core/runtime_kit/audio_lease_bus.dart';

enum GameSfx {
  forge,
  merge,
  hit,
  kill,
  coin,
  bombThrow,
  boom,
  wallHit,
  error,
  victory,
  click,
}

class AudioService {
  AudioService({
    this.enabledForPlatform = true,
    AudioLeaseBus? leaseBus,
  }) : _leaseBus = leaseBus ?? AudioLeaseBus.shared;

  final bool enabledForPlatform;
  final AudioLeaseBus _leaseBus;
  final List<AudioPlayer> _sfxPool = <AudioPlayer>[];
  AudioPlayer? _bgmPlayer;
  int _poolIndex = 0;
  bool _initialized = false;
  bool _bgmPlaying = false;
  bool _appPaused = false;
  bool _musicListenerAttached = false;
  bool _musicEnabled = false;
  bool _soundEnabled = true;
  bool _hapticEnabled = true;

  @visibleForTesting
  bool get shouldPlayBgm => !_appPaused && _leaseBus.canEmitBgm;

  static const Map<GameSfx, String> _sfxFiles = {
    GameSfx.forge: 'audio/sfx_forge.wav',
    GameSfx.merge: 'audio/sfx_merge.wav',
    GameSfx.hit: 'audio/sfx_hit.wav',
    GameSfx.kill: 'audio/sfx_kill.wav',
    GameSfx.coin: 'audio/sfx_coin.wav',
    GameSfx.bombThrow: 'audio/sfx_bomb_throw.wav',
    GameSfx.boom: 'audio/sfx_boom.wav',
    GameSfx.wallHit: 'audio/sfx_wall_hit.wav',
    GameSfx.error: 'audio/sfx_error.wav',
    GameSfx.victory: 'audio/sfx_victory.wav',
    GameSfx.click: 'audio/sfx_click.wav',
  };

  Future<void> init({
    required bool sound,
    required bool music,
    required bool haptic,
  }) async {
    _soundEnabled = sound;
    _musicEnabled = music;
    _hapticEnabled = haptic;
    _leaseBus.setUserOptIn(_musicEnabled);
    if (!enabledForPlatform || _initialized) {
      _attachMusicListener();
      return;
    }
    _initialized = true;
    try {
      for (int i = 0; i < 6; i++) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        _sfxPool.add(p);
      }
      _bgmPlayer = AudioPlayer();
      await _bgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer!.setVolume(0.32);
      if (shouldPlayBgm) {
        await _startBgm();
      }
      _attachMusicListener();
    } catch (e) {
      _attachMusicListener();
      debugPrint('AudioService init skipped: $e');
    }
  }

  void _attachMusicListener() {
    if (_musicListenerAttached) return;
    _musicListenerAttached = true;
    _leaseBus.addListener(_syncBgmPlayback);
  }

  void _syncBgmPlayback() {
    if (!enabledForPlatform || _bgmPlayer == null) return;
    if (shouldPlayBgm) {
      _startBgm();
    } else {
      _stopBgm();
    }
  }

  void updatePreferences({
    required bool sound,
    required bool music,
    required bool haptic,
  }) {
    _soundEnabled = sound;
    _hapticEnabled = haptic;
    if (_musicEnabled != music) {
      _musicEnabled = music;
      _leaseBus.setUserOptIn(_musicEnabled);
      _syncBgmPlayback();
    }
  }

  Future<void> _startBgm() async {
    if (!enabledForPlatform || _bgmPlayer == null || _bgmPlaying) return;
    try {
      await _bgmPlayer!.play(AssetSource('audio/bgm_inferno.wav'));
      _bgmPlaying = true;
    } catch (_) {}
  }

  Future<void> _stopBgm() async {
    if (!enabledForPlatform || _bgmPlayer == null || !_bgmPlaying) return;
    try {
      await _bgmPlayer!.pause();
      _bgmPlaying = false;
    } catch (_) {}
  }

  void onAppPaused() {
    _appPaused = true;
    _stopBgm();
  }

  void onAppResumed() {
    _appPaused = false;
    _syncBgmPlayback();
  }

  void playSfx(GameSfx sfx, {double volume = 0.72}) {
    if (!_soundEnabled || !enabledForPlatform || _sfxPool.isEmpty) return;
    final path = _sfxFiles[sfx];
    if (path == null) return;
    final player = _sfxPool[_poolIndex % _sfxPool.length];
    _poolIndex++;
    try {
      player.stop();
      player.setVolume(volume);
      player.play(AssetSource(path));
    } catch (_) {}
  }

  void hapticMerge() {
    if (!_hapticEnabled || !enabledForPlatform) return;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  void hapticLight() {
    if (!_hapticEnabled || !enabledForPlatform) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void hapticHeavy() {
    if (!_hapticEnabled || !enabledForPlatform) return;
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> dispose() async {
    if (_musicListenerAttached) {
      _leaseBus.removeListener(_syncBgmPlayback);
      _musicListenerAttached = false;
    }
    for (final p in _sfxPool) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _sfxPool.clear();
    try {
      await _bgmPlayer?.dispose();
    } catch (_) {}
    _bgmPlayer = null;
  }
}
