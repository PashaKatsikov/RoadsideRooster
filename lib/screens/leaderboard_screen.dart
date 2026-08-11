import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/game_controller.dart';
import '../widgets/coin_icon.dart';
import '../widgets/hud_bar.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    final entries = game.leaderboard;
    final rank = game.playerRank;

    return Scaffold(
      backgroundColor: AppColors.roadDark,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon:
                              const Icon(Icons.arrow_back, color: Colors.white),
                        ),
                        Flexible(
                          child: Text('Ranking',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.title(22)),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.panel,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('Your rank: #$rank',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.title(14, color: AppColors.gold)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final e = entries[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: e.isPlayer
                          ? AppColors.green.withValues(alpha: 0.22)
                          : AppColors.panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: e.isPlayer ? AppColors.green : Colors.white10,
                      ),
                    ),
                    child: Row(
                      children: [
                        _rankBadge(i + 1),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(e.name,
                                  style: AppTheme.title(16,
                                      color: e.isPlayer
                                          ? AppColors.green
                                          : Colors.white)),
                              Text('Level ${e.level}',
                                  style: AppTheme.title(11,
                                      color: AppColors.textMuted)),
                            ],
                          ),
                        ),
                        const CoinIcon(size: 18),
                        const SizedBox(width: 6),
                        Text(formatNumber(e.score),
                            style: AppTheme.title(16)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rankBadge(int rank) {
    Color color;
    switch (rank) {
      case 1:
        color = AppColors.gold;
        break;
      case 2:
        color = const Color(0xFFC0C0C0);
        break;
      case 3:
        color = const Color(0xFFCD7F32);
        break;
      default:
        color = AppColors.panelLight;
    }
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text('$rank',
          style: AppTheme.title(15,
              color: rank <= 3 ? Colors.black : Colors.white)),
    );
  }
}
