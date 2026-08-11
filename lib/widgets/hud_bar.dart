import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/game_controller.dart';
import 'coin_icon.dart';

/// A rounded balance readout, e.g. the coin or token counter in the HUD.
class CurrencyPill extends StatelessWidget {
  const CurrencyPill({
    super.key,
    required this.icon,
    required this.value,
    this.onTap,
  });

  final Widget icon;
  final String value;
  final VoidCallback? onTap;

  /// Coin balance pill.
  factory CurrencyPill.coins(String value, {VoidCallback? onTap}) =>
      CurrencyPill(icon: const CoinIcon(size: 20), value: value, onTap: onTap);

  /// Token balance pill.
  factory CurrencyPill.tokens(String value, {VoidCallback? onTap}) =>
      CurrencyPill(icon: const TokenIcon(size: 19), value: value, onTap: onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.panel.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 6),
            // A seven-figure balance on a narrow portrait HUD has to give way
            // rather than push the rest of the bar off screen.
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.title(15),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.add_circle, color: AppColors.green, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class LevelPill extends StatelessWidget {
  const LevelPill({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.gold,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${game.level}',
              style: AppTheme.title(13, color: Colors.black),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: game.levelProgress,
                minHeight: 8,
                backgroundColor: Colors.white12,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.green),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String formatNumber(int value) {
  final s = value.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return buf.toString();
}
