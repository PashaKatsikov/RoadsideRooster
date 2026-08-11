import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_assets.dart';
import '../core/haptics_service.dart';
import '../core/theme.dart';
import '../data/skins.dart';
import '../state/game_controller.dart';
import '../widgets/daily_bonus_dialog.dart';
import '../widgets/fortune_wheel.dart';
import '../widgets/hud_bar.dart';
import '../widgets/rooster_actor.dart';
import '../widgets/settings_dialog.dart';
import 'game_screen.dart';
import 'leaderboard_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _loop;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFirstFrame());
  }

  @override
  void dispose() {
    _entrance.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _afterFirstFrame() async {
    final game = context.read<GameController>();
    game.completeOnboarding();
    if (game.canClaimDaily && mounted) {
      await showDailyBonusDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    final skin = Skins.byId(game.activeSkin);
    final portrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Slowly drifting and zooming background for life.
          AnimatedBuilder(
            animation: _loop,
            builder: (context, child) {
              final t = _loop.value * 2 * math.pi;
              final scale = 1.06 + 0.03 * math.sin(t);
              return Transform.scale(
                scale: scale,
                child: Transform.translate(
                  offset: Offset(6 * math.sin(t), 4 * math.cos(t * 0.7)),
                  child: child,
                ),
              );
            },
            child: Image.asset(AppAssets.bgFull, fit: BoxFit.cover),
          ),
          // Animated soft coloured glows behind the content.
          AnimatedBuilder(
            animation: _loop,
            builder: (context, _) => CustomPaint(
              painter: _GlowPainter(_loop.value),
              size: Size.infinite,
            ),
          ),
          // Darkening scrim with a vignette feel.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.1,
                colors: [Color(0x33000000), Color(0xCC141414)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.0,
                  end: 0.5,
                  beginOffset: const Offset(0, -24),
                  child: _topBar(context, game),
                ),
                // Landscape puts the hero and the menu side by side; portrait
                // stacks them, hero on top.
                Expanded(
                  child: portrait
                      ? Column(
                          children: [
                            Expanded(flex: 5, child: _hero(skin, true)),
                            Expanded(flex: 4, child: _menu(context, game, true)),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(flex: 5, child: _hero(skin, false)),
                            Expanded(
                                flex: 4, child: _menu(context, game, false)),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, GameController game) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // The balances are the numbers players actually read, so they get
          // their natural width first and the level pill — whose progress bar
          // loses nothing by being shorter — takes whatever is left.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: const LevelPill(),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.settings_outlined, color: Colors.white),
                tooltip: 'Settings',
                onPressed: () {
                  HapticsService.instance.selection();
                  showSettingsDialog(context);
                },
              ),
              const SizedBox(width: 4),
              CurrencyPill.coins(formatNumber(game.coins)),
              const SizedBox(width: 10),
              CurrencyPill.tokens(formatNumber(game.tokens)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hero(Skin skin, bool portrait) {
    // Stacked over the menu the hero gets the full width, so it can afford to
    // be bigger than when it shares the row with it.
    final logoHeight = portrait ? 108.0 : 84.0;
    final roosterSize = portrait ? 200.0 : 150.0;
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.1,
                  end: 0.6,
                  beginOffset: const Offset(0, -20),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, child) {
                      final s = 1 + 0.03 * math.sin(_loop.value * 2 * math.pi);
                      return Transform.scale(scale: s, child: child);
                    },
                    child: SizedBox(
                      height: logoHeight,
                      child:
                          Image.asset(AppAssets.gameName, fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Floating rooster on a soft glowing pad.
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.2,
                  end: 0.75,
                  beginOffset: const Offset(0, 30),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, child) {
                      final t = _loop.value * 2 * math.pi;
                      return Transform.translate(
                        offset: Offset(0, -6 * math.sin(t)),
                        child: child,
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: roosterSize,
                          height: roosterSize,
                          child: RoosterActor(
                              mode: RoosterMode.idle, skin: skin),
                        ),
                        // Ground shadow that breathes with the float.
                        AnimatedBuilder(
                          animation: _loop,
                          builder: (context, _) {
                            final t = _loop.value * 2 * math.pi;
                            final w = roosterSize * (0.6 + 0.07 * math.sin(t));
                            return Container(
                              width: w,
                              height: 14,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                gradient: const RadialGradient(
                                  colors: [
                                    Color(0x66000000),
                                    Color(0x00000000)
                                  ],
                                ),
                              ),
                            );
                          },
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

  Widget _menu(BuildContext context, GameController game, bool portrait) {
    // The tiles slide in from the side they sit on: from the right in landscape,
    // from below when stacked under the hero.
    final slideFrom = portrait ? const Offset(0, 40) : const Offset(40, 0);
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: portrait
                ? const EdgeInsets.fromLTRB(24, 0, 24, 16)
                : const EdgeInsets.fromLTRB(8, 8, 24, 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.25,
                  end: 0.7,
                  beginOffset: slideFrom,
                  child: _PlayButton(
                    pulse: _loop,
                    onTap: () {
                      HapticsService.instance.light();
                      _open(context, const GameScreen());
                    },
                  ),
                ),
                const SizedBox(height: 14),
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.35,
                  end: 0.8,
                  beginOffset: slideFrom,
                  child: Row(
                    children: [
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.checkroom,
                          label: 'Shop',
                          color: AppColors.token,
                          onTap: () => _open(context, const ShopScreen()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.leaderboard,
                          label: 'Ranking',
                          color: AppColors.gold,
                          onTap: () =>
                              _open(context, const LeaderboardScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _FadeSlideIn(
                  animation: _entrance,
                  start: 0.45,
                  end: 0.9,
                  beginOffset: slideFrom,
                  child: Row(
                    children: [
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.casino,
                          label: game.canSpinWheel ? 'Free Spin!' : 'Wheel',
                          color: AppColors.danger,
                          badge: game.canSpinWheel,
                          pulse: _loop,
                          onTap: () {
                            HapticsService.instance.selection();
                            showFortuneWheelDialog(context);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.card_giftcard,
                          label: 'Daily',
                          color: AppColors.green,
                          badge: game.canClaimDaily,
                          pulse: _loop,
                          onTap: () {
                            HapticsService.instance.selection();
                            showDailyBonusDialog(context);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved =
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

/// Fades and slides a child in once, based on a shared entrance animation and a
/// time window [start]..[end] (both 0..1). Lets us stagger the whole menu.
class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({
    required this.animation,
    required this.start,
    required this.end,
    required this.beginOffset,
    required this.child,
  });

  final Animation<double> animation;
  final double start;
  final double end;
  final Offset beginOffset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final raw = ((animation.value - start) / (end - start)).clamp(0.0, 1.0);
        final t = Curves.easeOutCubic.transform(raw);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: beginOffset * (1 - t),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Two soft coloured blobs that drift behind the menu.
class _GlowPainter extends CustomPainter {
  _GlowPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * 2 * math.pi;
    void blob(Offset c, double r, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r))
        ..blendMode = BlendMode.plus;
      canvas.drawCircle(c, r, paint);
    }

    blob(
      Offset(size.width * (0.25 + 0.04 * math.sin(a)),
          size.height * (0.35 + 0.05 * math.cos(a))),
      size.shortestSide * 0.5,
      const Color(0x334CAF50),
    );
    blob(
      Offset(size.width * (0.8 + 0.05 * math.cos(a * 0.8)),
          size.height * (0.6 + 0.05 * math.sin(a * 1.2))),
      size.shortestSide * 0.55,
      const Color(0x2AFFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) => oldDelegate.t != t;
}

class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.onTap, required this.pulse});
  final VoidCallback onTap;
  final Animation<double> pulse;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: widget.pulse,
        builder: (context, child) {
          final p = (math.sin(widget.pulse.value * 2 * math.pi) + 1) / 2;
          final scale = (_down ? 0.96 : 1.0) * (1 + 0.015 * p);
          return Transform.scale(
            scale: scale,
            child: Container(
              height: 84,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.green, AppColors.greenDark],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.35 + 0.25 * p),
                    blurRadius: 18 + 10 * p,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    child!,
                    // Diagonal shine sweep.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Align(
                          alignment: Alignment(-2 + 4 * widget.pulse.value, 0),
                          child: Transform.rotate(
                            angle: 0.5,
                            child: Container(
                              width: 50,
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.play_circle_fill, color: Colors.white, size: 38),
              const SizedBox(width: 10),
              Text('PLAY', style: AppTheme.title(30, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatefulWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.badge = false,
    this.pulse,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool badge;
  final Animation<double>? pulse;

  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: Container(
          height: 76,
          decoration: BoxDecoration(
            color: AppColors.panel.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: widget.color.withValues(alpha: 0.6), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.icon, color: widget.color, size: 28),
                    const SizedBox(height: 4),
                    Text(widget.label, style: AppTheme.title(14)),
                  ],
                ),
              ),
              if (widget.badge)
                Positioned(
                  top: 8,
                  right: 8,
                  child: _PulsingBadge(pulse: widget.pulse),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PulsingBadge extends StatelessWidget {
  const _PulsingBadge({required this.pulse});
  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: AppColors.danger,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.7),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
    final p = pulse;
    if (p == null) return dot;
    return AnimatedBuilder(
      animation: p,
      builder: (context, child) {
        final s = 1 + 0.35 * ((math.sin(p.value * 2 * math.pi) + 1) / 2);
        return Transform.scale(scale: s, child: child);
      },
      child: dot,
    );
  }
}
