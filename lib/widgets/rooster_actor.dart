import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/theme.dart';
import '../data/skins.dart';

enum RoosterMode { idle, jump, dead }

/// Draws and animates the rooster.
///
/// Instead of playing a long flip-book of pre-rendered frames, the actor
/// cross-fades between three poses (idle, jump, dead) and drives the motion
/// procedurally (bob, squash-and-stretch, rotation). That keeps the animation
/// smooth at any frame rate and the app tiny, and it lets the hop stay exactly
/// in sync with whatever duration the game asks for.
class RoosterActor extends StatefulWidget {
  const RoosterActor({
    super.key,
    required this.mode,
    required this.skin,
    this.onJumpComplete,
    this.jumpDurationMs = 520,
  });

  final RoosterMode mode;
  final Skin skin;
  final VoidCallback? onJumpComplete;
  final int jumpDurationMs;

  @override
  State<RoosterActor> createState() => _RoosterActorState();
}

class _RoosterActorState extends State<RoosterActor>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _hop;
  late final AnimationController _dead;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _hop = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.jumpDurationMs),
    );
    _dead = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _hop.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onJumpComplete?.call();
    });
    if (widget.mode == RoosterMode.jump) _hop.forward(from: 0);
    if (widget.mode == RoosterMode.dead) _dead.forward(from: 0);
  }

  @override
  void didUpdateWidget(RoosterActor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.jumpDurationMs != oldWidget.jumpDurationMs) {
      _hop.duration = Duration(milliseconds: widget.jumpDurationMs);
    }
    if (widget.mode == oldWidget.mode) return;
    switch (widget.mode) {
      case RoosterMode.jump:
        _hop.forward(from: 0);
        break;
      case RoosterMode.dead:
        _dead.forward(from: 0);
        break;
      case RoosterMode.idle:
        _hop.stop();
        break;
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _hop.dispose();
    _dead.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_idle, _hop, _dead]),
        builder: (context, _) {
          switch (widget.mode) {
            case RoosterMode.idle:
              return _buildIdle();
            case RoosterMode.jump:
              return _buildJump();
            case RoosterMode.dead:
              return _buildDead();
          }
        },
      ),
    );
  }

  // --- Poses ------------------------------------------------------------

  /// Breathing bob — no sway, no peck tilt.
  Widget _buildIdle() {
    final breath = math.sin(_idle.value * 4 * math.pi);

    return _transform(
      dy: -0.016 * breath,
      scaleX: 1 - 0.018 * breath,
      scaleY: 1 + 0.018 * breath,
      rotation: 0,
      child: _poses({AppAssets.roosterIdle: 1}),
    );
  }

  /// Crouch, launch with wings out, then absorb the landing.
  Widget _buildJump() {
    final t = _hop.value;
    // Airborne pose fades in just after take-off and back out before landing.
    final air = _window(t, 0.12, 0.21, 0.80, 0.90);

    double dy = 0;
    var scaleX = 1.0;
    var scaleY = 1.0;
    if (t < 0.16) {
      // Compress into the ground before pushing off.
      final p = Curves.easeOut.transform(t / 0.16);
      dy = 0.018 * p;
      scaleX = 1 + 0.13 * p;
      scaleY = 1 - 0.17 * p;
    } else if (t > 0.86) {
      // Squash on impact and spring back.
      final p = math.sin(((t - 0.86) / 0.14).clamp(0.0, 1.0) * math.pi);
      dy = 0.012 * p;
      scaleX = 1 + 0.11 * p;
      scaleY = 1 - 0.13 * p;
    } else {
      // Stretch slightly while flying.
      scaleY = 1 + 0.05 * air;
      scaleX = 1 - 0.02 * air;
    }

    return _transform(
      dy: dy,
      scaleX: scaleX,
      scaleY: scaleY,
      // Pitches forward off the ground and rocks back to plant the feet.
      rotation: (0.10 - 0.24 * t) * air,
      child: _poses({
        AppAssets.roosterIdle: 1 - air,
        AppAssets.roosterJump: air,
      }),
    );
  }

  /// Flattened on impact, then settling.
  Widget _buildDead() {
    final settle = Curves.easeOutBack.transform(_dead.value).clamp(0.0, 1.0);
    return _transform(
      dy: 0,
      scaleX: 1.16 - 0.16 * settle,
      scaleY: 0.82 + 0.18 * settle,
      rotation: 0,
      child: _poses({AppAssets.roosterDead: 1}),
    );
  }

  // --- Helpers ----------------------------------------------------------

  /// Stacks the given poses at the given opacities, tinted by the active skin.
  Widget _poses(Map<String, double> weights) {
    final layers = <Widget>[];
    weights.forEach((asset, weight) {
      if (weight <= 0.001) return;
      layers.add(Positioned.fill(
        child: Opacity(
          opacity: weight.clamp(0.0, 1.0),
          child: Image.asset(asset, fit: BoxFit.contain),
        ),
      ));
    });

    Widget body = Stack(fit: StackFit.expand, children: layers);
    if (widget.skin.tintStrength > 0) {
      body = ColorFiltered(
        colorFilter: ColorFilter.mode(
          widget.skin.tint.withValues(alpha: widget.skin.tintStrength),
          BlendMode.srcATop,
        ),
        child: body,
      );
    }
    if (widget.skin.golden) {
      body = Stack(
        fit: StackFit.expand,
        children: [
          // Soft halo so the premium skin reads as special.
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              heightFactor: 0.8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.coin.withValues(alpha: 0.4),
                      AppColors.coin.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body,
        ],
      );
    }
    return body;
  }

  /// Applies the procedural motion. Offsets and scales are fractions of the
  /// actor box, anchored at the feet so squashing never lifts the rooster off
  /// the ground.
  Widget _transform({
    required double dy,
    required double scaleX,
    required double scaleY,
    required double rotation,
    required Widget child,
  }) {
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight.isFinite ? c.maxHeight : 0.0;
        return Transform.translate(
          offset: Offset(0, dy * h),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateZ(rotation)
              ..scaleByDouble(scaleX, scaleY, 1, 1),
            child: child,
          ),
        );
      },
    );
  }
}

/// Smooth 0 -> 1 -> 0 window with eased shoulders at the four given points.
double _window(double t, double a, double b, double c, double d) {
  if (t <= a || t >= d) return 0;
  if (t < b) return Curves.easeInOut.transform((t - a) / (b - a));
  if (t <= c) return 1;
  return Curves.easeInOut.transform((d - t) / (d - c));
}
