import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_assets.dart';
import '../core/theme.dart';
import '../data/skins.dart';
import '../state/game_controller.dart';
import '../widgets/hud_bar.dart';

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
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
                          child: Text('Shop',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.title(22)),
                        ),
                      ],
                    ),
                  ),
                  // The balances matter more than the title, so they get the
                  // larger share when the bar runs out of room.
                  Flexible(
                    flex: 2,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                            child:
                                CurrencyPill.coins(formatNumber(game.coins))),
                        const SizedBox(width: 8),
                        Flexible(
                            child:
                                CurrencyPill.tokens(formatNumber(game.tokens))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  _section('Rooster Skins'),
                  GridView.extent(
                    // Fits four cards across a landscape phone and two or three
                    // across a portrait one, instead of squeezing four either way.
                    maxCrossAxisExtent: 170,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.82,
                    children: [
                      for (final s in Skins.all) _SkinCard(skin: s),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child:
            Text(title, style: AppTheme.title(16, color: AppColors.textMuted)),
      );
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({required this.skin});
  final Skin skin;

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    final owned = game.ownsSkin(skin.id);
    final active = game.activeSkin == skin.id;

    Widget preview =
        Image.asset(AppAssets.roosterIdle, fit: BoxFit.contain);
    if (skin.tintStrength > 0) {
      preview = ColorFiltered(
        colorFilter: ColorFilter.mode(
          skin.tint.withValues(alpha: skin.tintStrength),
          BlendMode.srcATop,
        ),
        child: preview,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? AppColors.green : Colors.white12,
          width: active ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Expanded(child: preview),
          Text(skin.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.title(12)),
          const SizedBox(height: 6),
          _actionButton(context, game, owned, active),
        ],
      ),
    );
  }

  Widget _actionButton(
      BuildContext context, GameController game, bool owned, bool active) {
    if (active) {
      return _pill('Active', AppColors.greenDark, null);
    }
    if (owned) {
      return _pill('Select', AppColors.green, () => game.selectSkin(skin.id));
    }
    final priceLabel = skin.isPremium
        ? '${skin.tokenPrice} tokens'
        : formatNumber(skin.coinPrice);
    return _pill(priceLabel, skin.isPremium ? AppColors.token : AppColors.gold,
        () {
      final ok = game.buySkin(skin);
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Not enough funds'),
          backgroundColor: AppColors.danger,
        ));
      } else {
        game.selectSkin(skin.id);
      }
    });
  }

  Widget _pill(String text, Color color, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.title(12,
                  color: color == AppColors.gold ? Colors.black : Colors.white)),
        ),
      ),
    );
  }
}
