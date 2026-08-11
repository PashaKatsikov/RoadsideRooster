import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/audio_service.dart';
import '../core/theme.dart';
import '../relay/core/landing.dart';
import '../relay/relay_coordinator.dart';
import '../relay/stage/offline_stage.dart';
import '../relay/stage/permission_stage.dart';
import '../relay/stage/portal_stage.dart';
import '../relay/wire/alert_channel.dart';
import '../relay/wire/beacon_keystore.dart';
import '../screens/home_screen.dart';

// ============================================================
// BOOT SCREEN — the ONLY startup surface
// ============================================================
// Shows the Roadside Rooster loading art + progress bar while
// [RelayCoordinator.decide] resolves, then destructures the sealed
// `Landing` and pushes exactly one route. All routing logic lives
// in `relay/`; this file only switches on the outcome.
// ============================================================

class BootScreen extends StatefulWidget {
  const BootScreen({
    super.key,
    required this.coordinator,
    required this.keystore,
    required this.alerts,
  });

  final RelayCoordinator coordinator;
  final BeaconKeystore keystore;
  final AlertChannel alerts;

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _dotsPeriod = Duration(milliseconds: 1200);

  // The bar is split so it never reads 100% while the player is still
  // waiting. The coordinator only resolves the route; the chosen landing
  // then has to warm up (audio engine, sprite cache), and that work owns
  // the tail of the bar. The last percent is spent at the hand-off.
  static const double _decideShare = 0.8;
  static const double _audioShare = 0.83;
  static const double _readyShare = 0.98;

  double _progress = 0.04;
  bool _landed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(vsync: this, duration: _dotsPeriod)..repeat();
    _drive();
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  Future<void> _drive() async {
    final Landing outcome = await widget.coordinator
        .decide(onProgress: (double v) => _setProgress(v * _decideShare));
    if (!mounted || _landed) return;
    _landed = true;

    final Widget next = switch (outcome) {
      GameLanding() => await _buildGameLanding(),
      PortalLanding(url: final String url) => _buildPortalLanding(url: url),
      OfflineLanding() => _buildOfflineLanding(),
    };
    if (!mounted) return;

    // A no-connection boot never "finished" — jump straight to the
    // no-wifi screen and leave the bar wherever the pipeline stopped it
    // (well under 100%). Only a real landing (game / portal) fills the
    // bar to 100% and holds it briefly so the completion is seen.
    if (outcome is! OfflineLanding) {
      _setProgress(1);
      await _settle();
      if (!mounted) return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => next),
    );
  }

  Future<Widget> _buildGameLanding() async {
    // The game handles both orientations itself, so nothing is locked here.
    // Audio boots on this branch and nowhere else, so the gray flow never
    // opens an audio device or plays music.
    await AudioService.instance.init();
    _setProgress(_audioShare);
    await _warmGameArt();
    return const HomeScreen();
  }

  Widget _buildPortalLanding({required String url}) {
    if (widget.keystore.shouldInvitePermission) {
      return PermissionStage(
        keystore: widget.keystore,
        alerts: widget.alerts,
        destinationUrl: url,
      );
    }
    return PortalStage(
      url: url,
      keystore: widget.keystore,
      alerts: widget.alerts,
    );
  }

  Widget _buildOfflineLanding() {
    return OfflineStage(
      onRetryBuild: (_) => BootScreen(
        coordinator: widget.coordinator,
        keystore: widget.keystore,
        alerts: widget.alerts,
      ),
    );
  }

  Future<void> _warmGameArt() async {
    final List<String> art = AppAssets.preload;
    for (int i = 0; i < art.length; i++) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(art[i]), context);
      } catch (_) {}
      _setProgress(
        _audioShare + (_readyShare - _audioShare) * ((i + 1) / art.length),
      );
    }
  }

  void _setProgress(double value) {
    final double next = value.clamp(0.0, 1.0);
    if (!mounted || (next - _progress).abs() < 0.001) return;
    setState(() => _progress = next);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 280));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.splash,
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool isLandscape = orientation == Orientation.landscape;
          final Size size = MediaQuery.sizeOf(context);
          final String bg = isLandscape
              ? AppAssets.loadingHorizontal
              : AppAssets.loadingVertical;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(bg, fit: BoxFit.cover, frameBuilder: _fadeIn),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0x66000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x73000000),
                    ],
                    stops: <double>[0, 0.34, 0.62, 1],
                  ),
                ),
              ),
              // No SafeArea: the cutout inset is applied on one side only,
              // which pushes the whole column off the horizontal centre in
              // landscape. Symmetric padding keeps it centred instead.
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 48 : 24,
                  vertical: isLandscape ? 24 : 28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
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
                    _LoadingText(
                      animation: _dots,
                      fontSize: isLandscape ? 33 : 28.6,
                    ),
                    SizedBox(height: isLandscape ? 21 : 18),
                    _ProgressBar(
                      progress: _progress,
                      width: isLandscape
                          ? math.min(630.0, size.width * 0.7)
                          : math.min(364.0, size.width * 0.86),
                      height: isLandscape ? 27 : 23.4,
                      labelSize: isLandscape ? 16.5 : 14.3,
                    ),
                    SizedBox(height: isLandscape ? 16 : 24),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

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
  const _LoadingText({required this.animation, required this.fontSize});

  final Animation<double> animation;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, _) {
        final int dotCount = (animation.value * 4).floor() % 4;
        final String dots = '.' * dotCount;
        return Text(
          'Loading$dots',
          style: AppTheme.title(fontSize, color: Colors.white).copyWith(
            shadows: const <Shadow>[
              Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.progress,
    required this.width,
    required this.height,
    required this.labelSize,
  });

  final double progress;
  final double width;
  final double height;
  final double labelSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(height * 0.67),
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Stack(
        children: <Widget>[
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[AppColors.green, AppColors.gold],
                ),
                borderRadius: BorderRadius.circular(height * 0.67),
              ),
            ),
          ),
          Center(
            child: Text(
              '${(progress * 100).round()}%',
              style: AppTheme.title(labelSize, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
