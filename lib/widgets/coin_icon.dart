import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/theme.dart';

/// The soft-currency icon: a plain gold coin with the game's rooster crest.
///
/// Deliberately not a Material money icon — those are stamped with a currency
/// symbol, and nothing in this game is tied to real money.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppAssets.coin,
      width: size,
      height: size,
      // Decode at the size we actually draw; the source is 128px square.
      cacheWidth: (size * 3).round().clamp(24, 128),
      filterQuality: FilterQuality.medium,
    );
  }
}

/// The hard-currency icon: a cut gem, drawn as a shape so it never reads as
/// money either.
class TokenIcon extends StatelessWidget {
  const TokenIcon({super.key, this.size = 20, this.color = AppColors.token});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TokenPainter(color)),
    );
  }
}

class _TokenPainter extends CustomPainter {
  _TokenPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // A classic six-sided cut: flat table on top, tapering to a point.
    final table = h * 0.32;
    final outline = Path()
      ..moveTo(w * 0.28, h * 0.12)
      ..lineTo(w * 0.72, h * 0.12)
      ..lineTo(w * 0.95, table)
      ..lineTo(w * 0.5, h * 0.93)
      ..lineTo(w * 0.05, table)
      ..close();

    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, 0.45)!,
            color,
            Color.lerp(color, Colors.black, 0.28)!,
          ],
        ).createShader(Offset.zero & size),
    );

    // Facet lines from the table down to the point.
    final facets = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, w * 0.045)
      ..color = Colors.white.withValues(alpha: 0.45);
    canvas.drawLine(Offset(w * 0.05, table), Offset(w * 0.95, table), facets);
    canvas.drawLine(Offset(w * 0.28, h * 0.12), Offset(w * 0.38, table), facets);
    canvas.drawLine(Offset(w * 0.72, h * 0.12), Offset(w * 0.62, table), facets);
    canvas.drawLine(Offset(w * 0.38, table), Offset(w * 0.5, h * 0.93), facets);
    canvas.drawLine(Offset(w * 0.62, table), Offset(w * 0.5, h * 0.93), facets);
  }

  @override
  bool shouldRepaint(covariant _TokenPainter old) => old.color != color;
}
