import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/theme.dart';
import '../main.dart';
import 'home_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  double _progress = 0;
  bool _started = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _preload();
    }
  }

  Future<void> _preload() async {
    final start = DateTime.now();
    final assets = AppAssets.preload;
    for (var i = 0; i < assets.length; i++) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(assets[i]), context);
      } catch (_) {
        // Ignore individual asset failures — a missing sprite should not wedge
        // the player on the splash screen.
      }
      if (!mounted) return;
      setState(() => _progress = (i + 1) / assets.length);
    }
    // Keep the splash on screen for a minimum duration.
    final elapsed = DateTime.now().difference(start).inMilliseconds;
    if (elapsed < 1600) {
      await Future.delayed(Duration(milliseconds: 1600 - elapsed));
    }
    if (!mounted) return;
    await lockLandscape();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.splash,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isLandscape = orientation == Orientation.landscape;
          final size = MediaQuery.sizeOf(context);
          final bg = isLandscape
              ? AppAssets.loadingHorizontal
              : AppAssets.loadingVertical;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Both backdrops are framed with the rooster in the middle and
              // open sky above it, so a plain centred cover crop keeps the whole
              // bird — including its comb — on screen at any aspect ratio.
              Image.asset(bg, fit: BoxFit.cover, frameBuilder: _fadeIn),
              // Darken the sky and the asphalt so the logo and the progress bar
              // read cleanly over the artwork.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x66000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x73000000),
                    ],
                    stops: [0, 0.34, 0.62, 1],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isLandscape ? 48 : 24,
                    vertical: isLandscape ? 24 : 28,
                  ),
                  child: Column(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: size.height * (isLandscape ? 0.22 : 0.26),
                          maxWidth: size.width * (isLandscape ? 0.46 : 0.86),
                        ),
                        child: Image.asset(
                          AppAssets.gameName,
                          fit: BoxFit.contain,
                          frameBuilder: _fadeIn,
                        ),
                      ),
                      const Spacer(),
                      _LoadingText(animation: _dots),
                      const SizedBox(height: 14),
                      _ProgressBar(
                        progress: _progress,
                        width: isLandscape ? 420 : 280,
                      ),
                      SizedBox(height: isLandscape ? 16 : 24),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Fades artwork in once it is decoded, so nothing pops onto the screen while
/// the engine is still warming up.
Widget _fadeIn(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) {
  if (wasSynchronouslyLoaded) return child;
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: const Duration(milliseconds: 240),
    curve: Curves.easeOut,
    child: child,
  );
}

class _LoadingText extends StatelessWidget {
  const _LoadingText({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final dotCount = (animation.value * 4).floor() % 4;
        final dots = '.' * dotCount;
        return Text(
          'Loading$dots',
          style: AppTheme.title(22, color: Colors.white).copyWith(
            shadows: const [
              Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress, required this.width});

  final double progress;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 18,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Stack(
        children: [
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.green, AppColors.gold],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Center(
            child: Text(
              '${(progress * 100).round()}%',
              style: AppTheme.title(11, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
