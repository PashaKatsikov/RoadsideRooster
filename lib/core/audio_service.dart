import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'app_sounds.dart';

/// Central audio manager built on [flutter_soloud].
///
/// SoLoud runs its own software mixer on a single audio device, so the music
/// and every sound effect are mixed internally and always play in parallel.
/// Unlike a MediaPlayer/SoundPool combo it never fights over Android audio
/// focus, which is what would otherwise duck the music whenever an effect fires.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  bool Function()? _soundEnabled;
  bool Function()? _musicEnabled;

  static const double _musicVolume = 0.22;

  // Per-effect playback volume, so call sites stay simple and consistent.
  static const Map<String, double> _sfxVolume = {
    AppSounds.roosterJump: 0.5,
    AppSounds.roosterDead: 0.65,
    AppSounds.carStop: 0.5,
    AppSounds.carPass01: 0.16,
    AppSounds.carPass02: 0.16,
  };

  /// Resolved on demand rather than in a field, because reaching for
  /// [SoLoud.instance] opens the plugin's native library — which does not exist
  /// on a host that cannot play audio, such as a widget test. Every call below
  /// already treats a failing engine as "stay quiet", so the throw stays local.
  SoLoud get _soloud => SoLoud.instance;

  AudioSource? _musicSource;
  SoundHandle? _musicHandle;
  final Map<String, AudioSource> _sfxSources = {};
  final List<SoundHandle> _sfxHandles = [];

  bool _initialized = false;
  bool _musicPlaying = false;

  void bindSettings({
    required bool Function() soundEnabled,
    required bool Function() musicEnabled,
  }) {
    _soundEnabled = soundEnabled;
    _musicEnabled = musicEnabled;
  }

  bool get isMusicPlaying => _musicPlaying;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _soloud.init();
      // Plenty of simultaneous voices for overlapping effects plus music.
      _soloud.setMaxActiveVoiceCount(24);
    } catch (e) {
      debugPrint('AudioService.init engine: $e');
      return;
    }

    try {
      _musicSource = await _soloud.loadAsset('assets/${AppSounds.music}');
    } catch (e) {
      debugPrint('AudioService.init music: $e');
    }

    for (final asset in _sfxVolume.keys) {
      try {
        _sfxSources[asset] = await _soloud.loadAsset('assets/$asset');
      } catch (e) {
        debugPrint('AudioService.init sfx $asset: $e');
      }
    }
  }

  Future<void> startMusic() async {
    if (_musicEnabled?.call() == false) return;
    if (_musicPlaying) return;
    final src = _musicSource;
    if (src == null) return;
    try {
      _musicHandle = _soloud.play(src, volume: _musicVolume, looping: true);
      _musicPlaying = true;
    } catch (e) {
      debugPrint('AudioService.startMusic: $e');
    }
  }

  Future<void> stopMusic() async {
    final h = _musicHandle;
    _musicHandle = null;
    _musicPlaying = false;
    if (h != null) {
      try {
        await _soloud.stop(h);
      } catch (_) {}
    }
  }

  /// Pauses audio when the app is backgrounded (SoLoud keeps playing otherwise).
  Future<void> pauseForBackground() async {
    final h = _musicHandle;
    if (h != null) {
      try {
        _soloud.setPause(h, true);
      } catch (_) {}
    }
    await stopAllSfx();
  }

  /// Resumes background music when the app returns to the foreground.
  Future<void> resumeFromBackground() async {
    if (_musicEnabled?.call() == false) return;
    final h = _musicHandle;
    if (h != null) {
      try {
        _soloud.setPause(h, false);
      } catch (_) {}
    } else {
      // No active handle (e.g. never started) — start it fresh.
      await startMusic();
    }
  }

  Future<void> applyMusicSetting() async {
    if (_musicEnabled?.call() == false) {
      await stopMusic();
    } else {
      await startMusic();
    }
  }

  /// Fires a one-shot effect. Mixed by SoLoud, so it never ducks the music.
  Future<void> playSfx(String asset, {double volume = 1.0}) async {
    if (_soundEnabled?.call() == false) return;
    final src = _sfxSources[asset];
    if (src == null) return;
    try {
      final h = _soloud.play(src, volume: volume.clamp(0.0, 1.0));
      _sfxHandles.add(h);
      if (_sfxHandles.length > 24) {
        _sfxHandles.removeRange(0, _sfxHandles.length - 24);
      }
    } catch (e) {
      debugPrint('AudioService.playSfx($asset): $e');
    }
  }

  /// Immediately silences in-flight effects, e.g. when leaving the game so a
  /// crash or car sound does not bleed into the menu.
  Future<void> stopAllSfx() async {
    final handles = List<SoundHandle>.from(_sfxHandles);
    _sfxHandles.clear();
    for (final h in handles) {
      try {
        await _soloud.stop(h);
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await stopMusic();
    _sfxHandles.clear();
    _sfxSources.clear();
    _musicSource = null;
    try {
      _soloud.deinit();
    } catch (_) {}
    _initialized = false;
  }
}
