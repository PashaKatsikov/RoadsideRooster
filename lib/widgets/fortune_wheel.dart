import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/haptics_service.dart';
import '../core/theme.dart';
import '../state/game_controller.dart';
import '../state/rewards.dart';

Future<void> showFortuneWheelDialog(BuildContext context) {
  return showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => const _FortuneWheelDialog(),
  );
}

class _FortuneWheelDialog extends StatefulWidget {
  const _FortuneWheelDialog();

  @override
  State<_FortuneWheelDialog> createState() => _FortuneWheelDialogState();
}

class _FortuneWheelDialogState extends State<_FortuneWheelDialog>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _idle; // gentle glow pulse
  late final AnimationController _burst; // win celebration
  late Animation<double> _rotation;
  double _angle = 0;
  bool _spinning = false;
  WheelSegment? _won;
  int _wonIndex = -1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    );
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _rotation = const AlwaysStoppedAnimation(0);
  }

  @override
  void dispose() {
    _controller.dispose();
    _idle.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _spin(GameController game) {
    if (_spinning || !game.canSpinWheel) return;
    final result = game.rollWheel();
    final n = kWheelSegments.length;
    final seg = 2 * math.pi / n;
    final target = 2 * math.pi * 6 -
        (result.index * seg + seg / 2) -
        (_angle % (2 * math.pi));
    final end = _angle + target;
    _rotation = Tween<double>(begin: _angle, end: end).animate(
      CurvedAnimation(parent: _controller, curve: const _SpinCurve()),
    );
    HapticsService.instance.medium();
    setState(() {
      _spinning = true;
      _won = null;
      _wonIndex = -1;
    });
    _controller.forward(from: 0).whenComplete(() {
      _angle = end;
      game.applyWheelResult(result.segment);
      HapticsService.instance.heavy();
      _burst.forward(from: 0);
      setState(() {
        _spinning = false;
        _won = result.segment;
        _wonIndex = result.index;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    final canSpin = game.canSpinWheel;
    final remaining = game.wheelCooldownRemaining;

    final maxH = MediaQuery.of(context).size.height * 0.92;
    final wheelSize = MediaQuery.of(context).size.height < 480 ? 188.0 : 248.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH, maxWidth: 380),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF303030), Color(0xFF181818)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.5), width: 1.5),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black87, blurRadius: 30, offset: Offset(0, 12)),
            ],
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [AppColors.coin, AppColors.gold],
                    ).createShader(r),
                    child: Text('LUCKY WHEEL',
                        style: AppTheme.title(24, color: Colors.white)),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: wheelSize,
                    height: wheelSize + 18,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // The wheel plus glow and win burst.
                        Positioned(
                          top: 18,
                          child: SizedBox(
                            width: wheelSize,
                            height: wheelSize,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                AnimatedBuilder(
                                  animation: Listenable.merge(
                                      [_controller, _idle, _burst]),
                                  builder: (context, _) {
                                    final angle =
                                        _spinning ? _rotation.value : _angle;
                                    final glow =
                                        (math.sin(_idle.value * 2 * math.pi) +
                                                1) /
                                            2;
                                    return CustomPaint(
                                      size: Size(wheelSize, wheelSize),
                                      painter: _WheelPainter(
                                        angle: angle,
                                        wonIndex: _spinning ? -1 : _wonIndex,
                                        glow: glow,
                                        burst: _burst.value,
                                      ),
                                    );
                                  },
                                ),
                                // Center hub.
                                Container(
                                  width: wheelSize * 0.2,
                                  height: wheelSize * 0.2,
                                  decoration: BoxDecoration(
                                    gradient: const RadialGradient(
                                      colors: [
                                        Color(0xFFFFE082),
                                        AppColors.goldDark
                                      ],
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 3),
                                    boxShadow: const [
                                      BoxShadow(
                                          color: Colors.black54, blurRadius: 8),
                                    ],
                                  ),
                                  child: const Icon(Icons.star_rounded,
                                      color: Colors.white, size: 22),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Pointer at the very top, pressing into the wheel.
                        const Positioned(top: 0, child: _WheelPointer()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_won != null)
                    AnimatedBuilder(
                      animation: _burst,
                      builder: (context, child) {
                        final s = 0.6 +
                            0.4 *
                                Curves.elasticOut
                                    .transform(_burst.value.clamp(0.0, 1.0));
                        return Transform.scale(scale: s, child: child);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.green, AppColors.greenDark],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text('You won ${_won!.label}!',
                            style: AppTheme.title(18, color: Colors.white)),
                      ),
                    )
                  else if (!canSpin)
                    Text('Next spin in ${_fmt(remaining)}',
                        style: AppTheme.title(14, color: AppColors.textMuted)),
                  const SizedBox(height: 14),
                  _SpinButton(
                    pulse: _idle,
                    enabled: (_won == null) && (canSpin || _spinning),
                    label: _won != null
                        ? 'COLLECT'
                        : _spinning
                            ? 'SPINNING…'
                            : canSpin
                                ? 'SPIN'
                                : 'CLOSE',
                    onTap: () {
                      if (_won != null || (!canSpin && !_spinning)) {
                        Navigator.of(context).pop();
                      } else {
                        _spin(game);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return '${h}h ${m}m';
  }
}

/// Heavy-then-settle spin easing: fast start, long graceful slow-down.
class _SpinCurve extends Curve {
  const _SpinCurve();
  @override
  double transformInternal(double t) {
    final base = 1 - math.pow(1 - t, 3.4).toDouble();
    final settle = math.sin(t * math.pi * 2) * 0.004 * (1 - t);
    return (base + settle).clamp(0.0, 1.0);
  }
}

class _WheelPointer extends StatelessWidget {
  const _WheelPointer();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 38,
      child: CustomPaint(painter: _PointerPainter()),
    );
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(2, 4)
      ..quadraticBezierTo(size.width / 2, -4, size.width - 2, 4)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, false);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFF8B72), AppColors.danger],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.angle,
    required this.wonIndex,
    required this.glow,
    required this.burst,
  });

  final double angle;
  final int wonIndex;
  final double glow;
  final double burst;

  static const _palette = [
    [Color(0xFF54D178), Color(0xFF2C9349)], // green
    [Color(0xFFFFD24A), Color(0xFFC97F00)], // gold
    [Color(0xFF6FE2EE), Color(0xFF25A5B5)], // token
    [Color(0xFFB07BFF), Color(0xFF7B3FE4)], // purple
    [Color(0xFFFF8B72), Color(0xFFD63A28)], // red
    [Color(0xFFFFB74D), Color(0xFFE08400)], // orange
    [Color(0xFF9BE07A), Color(0xFF5FA83C)], // lime
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final n = kWheelSegments.length;
    final seg = 2 * math.pi / n;

    // Outer glow ring.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = AppColors.gold.withValues(alpha: 0.25 + 0.25 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.translate(-center.dx, -center.dy);

    final start = -math.pi / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    for (var i = 0; i < n; i++) {
      final a0 = start + i * seg;
      final colors = _palette[i % _palette.length];
      final isWin = i == wonIndex;
      final paint = Paint()
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: isWin ? [Colors.white, colors[0]] : [colors[0], colors[1]],
        ).createShader(rect);
      canvas.drawArc(rect, a0, seg, true, paint);

      // Divider lines between segments.
      final edge = Offset(
        center.dx + radius * math.cos(a0),
        center.dy + radius * math.sin(a0),
      );
      canvas.drawLine(
        center,
        edge,
        Paint()
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.5),
      );

      // Label.
      final mid = a0 + seg / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: kWheelSegments[i].label,
          style: AppTheme.title(13, color: Colors.white).copyWith(
            shadows: const [Shadow(color: Colors.black54, blurRadius: 2)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lr = radius * 0.64;
      final lx = center.dx + lr * math.cos(mid);
      final ly = center.dy + lr * math.sin(mid);
      canvas.save();
      canvas.translate(lx, ly);
      canvas.rotate(mid + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Studs around the rim for an arcade cabinet look.
    for (var i = 0; i < n; i++) {
      final a = start + i * seg;
      final sx = center.dx + (radius - 4) * math.cos(a);
      final sy = center.dy + (radius - 4) * math.sin(a);
      canvas.drawCircle(
        Offset(sx, sy),
        2.5,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    canvas.restore();

    // Rim.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..shader = const SweepGradient(
          colors: [
            AppColors.gold,
            Color(0xFFFFE082),
            AppColors.goldDark,
            AppColors.gold,
          ],
        ).createShader(rect),
    );

    // Win burst: expanding ring plus radiating sparks.
    if (burst > 0 && burst < 1) {
      final br = radius * (0.2 + burst * 1.1);
      canvas.drawCircle(
        center,
        br,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - burst)
          ..color = AppColors.coin.withValues(alpha: (1 - burst) * 0.9),
      );
      const sparks = 12;
      for (var i = 0; i < sparks; i++) {
        final a = (i / sparks) * 2 * math.pi;
        final d = radius * (0.4 + burst * 0.9);
        final p = Offset(
          center.dx + d * math.cos(a),
          center.dy + d * math.sin(a),
        );
        canvas.drawCircle(
          p,
          3 * (1 - burst),
          Paint()..color = AppColors.coin.withValues(alpha: 1 - burst),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.angle != angle ||
      old.wonIndex != wonIndex ||
      old.glow != glow ||
      old.burst != burst;
}

class _SpinButton extends StatelessWidget {
  const _SpinButton({
    required this.pulse,
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final Animation<double> pulse;
  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, child) {
          final p = (math.sin(pulse.value * 2 * math.pi) + 1) / 2;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: AppColors.green.withValues(alpha: 0.4 * p),
                        blurRadius: 16 * p + 4,
                        spreadRadius: 1,
                      ),
                    ]
                  : const [],
            ),
            child: child,
          );
        },
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: enabled ? AppColors.green : AppColors.panelLight,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () {
            HapticsService.instance.selection();
            onTap();
          },
          child: Text(label, style: AppTheme.title(17, color: Colors.white)),
        ),
      ),
    );
  }
}
