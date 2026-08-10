import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/game_controller.dart';
import '../state/rewards.dart';
import 'coin_icon.dart';
import 'hud_bar.dart';

Future<void> showDailyBonusDialog(BuildContext context) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _DailyBonusDialog(),
  );
}

class _DailyBonusDialog extends StatefulWidget {
  const _DailyBonusDialog();

  @override
  State<_DailyBonusDialog> createState() => _DailyBonusDialogState();
}

class _DailyBonusDialogState extends State<_DailyBonusDialog> {
  bool _claimed = false;
  DailyReward? _result;

  @override
  Widget build(BuildContext context) {
    final game = context.read<GameController>();
    final claimable = game.canClaimDaily;
    final pendingDay = game.pendingDailyReward.day;
    final alreadyClaimed = !claimable && !_claimed;

    return Dialog(
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Daily Bonus', style: AppTheme.title(24)),
              const SizedBox(height: 4),
              Text(
                _claimed
                    ? 'Reward collected!'
                    : alreadyClaimed
                        ? 'Already claimed. Come back tomorrow!'
                        : 'Come back every day for more!',
                style: AppTheme.title(13, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final r in kDailyRewards)
                    _DayCard(
                      reward: r,
                      isToday: claimable && r.day == pendingDay,
                      isClaimed: (_claimed || alreadyClaimed) &&
                          r.day == game.currentStreakDay,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_result != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('+${formatNumber(_result!.coins)}',
                        style: AppTheme.title(16, color: AppColors.coin)),
                    const SizedBox(width: 5),
                    const CoinIcon(size: 18),
                    if (_result!.tokens > 0) ...[
                      const SizedBox(width: 12),
                      Text('+${_result!.tokens}',
                          style: AppTheme.title(16, color: AppColors.token)),
                      const SizedBox(width: 5),
                      const TokenIcon(size: 17),
                    ],
                  ],
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: 220,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _claimed ? AppColors.greenDark : AppColors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    if (_claimed || alreadyClaimed) {
                      Navigator.of(context).pop();
                      return;
                    }
                    final res = game.claimDaily();
                    setState(() {
                      _claimed = true;
                      _result = res;
                    });
                  },
                  child: Text(
                    (_claimed || alreadyClaimed) ? 'Continue' : 'Claim',
                    style: AppTheme.title(17, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.reward,
    required this.isToday,
    required this.isClaimed,
  });

  final DailyReward reward;
  final bool isToday;
  final bool isClaimed;

  @override
  Widget build(BuildContext context) {
    final highlight = isToday;
    return Container(
      width: 84,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.gold.withValues(alpha: 0.18)
            : AppColors.panelLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight ? AppColors.gold : Colors.white10,
          width: highlight ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          Text('Day ${reward.day}',
              style: AppTheme.title(12, color: AppColors.textMuted)),
          const SizedBox(height: 6),
          reward.superChest
              ? const Icon(Icons.card_giftcard,
                  color: AppColors.token, size: 26)
              : const CoinIcon(size: 26),
          const SizedBox(height: 6),
          Text(
            reward.superChest ? 'CRATE' : formatNumber(reward.coins),
            style: AppTheme.title(12),
          ),
          if (isClaimed)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Icon(Icons.check_circle, color: AppColors.green, size: 16),
            ),
        ],
      ),
    );
  }
}
