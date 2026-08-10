import 'package:flutter/services.dart';

/// Central haptic-feedback manager.
///
/// Uses Flutter's built-in [HapticFeedback] impact constants, so no extra
/// plugin or Android `VIBRATE` permission is required. Every call is a no-op
/// when the player has switched vibration off in the settings.
class HapticsService {
  HapticsService._();
  static final HapticsService instance = HapticsService._();

  bool Function()? _enabled;

  void bindSettings({required bool Function() enabled}) {
    _enabled = enabled;
  }

  bool get _on => _enabled?.call() ?? true;

  /// Tiny tap — e.g. the rooster hopping forward.
  Future<void> light() async {
    if (!_on) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// Medium bump — e.g. landing, cashing out, levelling up.
  Future<void> medium() async {
    if (!_on) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Strong jolt — e.g. the crash.
  Future<void> heavy() async {
    if (!_on) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Light selection tick — e.g. UI taps.
  Future<void> selection() async {
    if (!_on) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
