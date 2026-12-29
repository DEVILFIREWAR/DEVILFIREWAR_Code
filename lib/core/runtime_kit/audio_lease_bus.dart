import 'package:flutter/foundation.dart';

/// Represents a single active mute lease held by a portal overlay or component.
final class AudioMuteLease {
  AudioMuteLease._(this._bus, this._tag);

  final AudioLeaseBus _bus;
  final Object _tag;
  bool _released = false;

  bool get isReleased => _released;

  void release() {
    if (_released) return;
    _released = true;
    _bus._removeLease(this);
  }
}

/// ChangeNotifier bus coordinating user BGM opt-in with temporary overlay leases.
final class AudioLeaseBus extends ChangeNotifier {
  AudioLeaseBus();

  static final AudioLeaseBus shared = AudioLeaseBus();

  final Set<AudioMuteLease> _leases = <AudioMuteLease>{};
  bool _userOptIn = false;

  bool get userOptIn => _userOptIn;
  bool get hasActiveLeases => _leases.isNotEmpty;
  bool get canEmitBgm => _userOptIn && _leases.isEmpty;

  void setUserOptIn(bool enabled) {
    final before = canEmitBgm;
    _userOptIn = enabled;
    if (before != canEmitBgm) {
      notifyListeners();
    }
  }

  AudioMuteLease acquireSilence([Object? tag]) {
    final before = canEmitBgm;
    final lease = AudioMuteLease._(this, tag ?? Object());
    _leases.add(lease);
    if (before != canEmitBgm) {
      notifyListeners();
    }
    return lease;
  }

  void revokeSilenceByTag(Object tag) {
    final before = canEmitBgm;
    final matching = _leases.where((l) => identical(l._tag, tag)).toList();
    for (final lease in matching) {
      lease._released = true;
      _leases.remove(lease);
    }
    if (before != canEmitBgm) {
      notifyListeners();
    }
  }

  void _removeLease(AudioMuteLease lease) {
    final before = canEmitBgm;
    _leases.remove(lease);
    if (before != canEmitBgm) {
      notifyListeners();
    }
  }
}
