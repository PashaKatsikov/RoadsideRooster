import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/audio_service.dart';
import '../core/haptics_service.dart';
import '../core/theme.dart';
import '../screens/web_view_screen.dart';
import '../state/game_controller.dart';

/// Public pages opened in the in-app browser.
const String kPrivacyPolicyUrl =
    'https://roadsideroosster.com/privacy-policy.html';
const String kSupportUrl = 'https://roadsideroosster.com/support.html';

/// Sound / music toggles persisted in [GameController].
Future<void> showSettingsDialog(BuildContext context) {
  return showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => const _SettingsDialog(),
  );
}

void _openWeb(BuildContext context, String title, String url) {
  HapticsService.instance.selection();
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => WebViewScreen(title: title, url: url),
    ),
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: AppColors.panel,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Header(onClose: () => Navigator.of(context).pop()),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                    child: Column(
                      children: [
                        _SettingTile(
                          icon: Icons.volume_up_rounded,
                          title: 'Sound effects',
                          subtitle: 'Hops, traffic and crashes',
                          value: game.soundEnabled,
                          onChanged: game.setSoundEnabled,
                        ),
                        const SizedBox(height: 12),
                        _SettingTile(
                          icon: Icons.music_note_rounded,
                          title: 'Music',
                          subtitle: 'Background soundtrack',
                          value: game.musicEnabled,
                          onChanged: (v) async {
                            game.setMusicEnabled(v);
                            await AudioService.instance.applyMusicSetting();
                          },
                        ),
                        const SizedBox(height: 12),
                        _SettingTile(
                          icon: Icons.vibration_rounded,
                          title: 'Vibration',
                          subtitle: 'Haptic feedback on hops and crashes',
                          value: game.vibrationEnabled,
                          onChanged: (v) {
                            game.setVibrationEnabled(v);
                            if (v) HapticsService.instance.selection();
                          },
                        ),
                        const SizedBox(height: 12),
                        _LinkTile(
                          icon: Icons.privacy_tip_rounded,
                          title: 'Privacy Policy',
                          onTap: () => _openWeb(
                            context,
                            'Privacy Policy',
                            kPrivacyPolicyUrl,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _LinkTile(
                          icon: Icons.help_outline_rounded,
                          title: 'Support',
                          onTap: () => _openWeb(
                            context,
                            'Support',
                            kSupportUrl,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.green, AppColors.greenDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          const Icon(Icons.settings_rounded, color: Colors.white, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Settings',
                style: AppTheme.title(20, color: Colors.white)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.panelLight,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (value ? AppColors.green : AppColors.textMuted)
                      .withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: value ? AppColors.green : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTheme.title(16)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: AppTheme.title(12, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.green,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: AppColors.roadDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable settings row that navigates somewhere, e.g. opens a web page.
class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.panelLight,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.token.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.link, color: AppColors.token),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.textMuted, size: 18),
                    const SizedBox(width: 8),
                    Text(title, style: AppTheme.title(16)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
