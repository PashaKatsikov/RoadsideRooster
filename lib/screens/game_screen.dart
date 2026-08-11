import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_assets.dart';
import '../core/app_sounds.dart';
import '../core/audio_service.dart';
import '../core/haptics_service.dart';
import '../core/theme.dart';
import '../data/difficulty.dart';
import '../data/skins.dart';
import '../state/game_controller.dart';
import '../state/round_controller.dart';
import '../widgets/coin_icon.dart';
import '../widgets/hud_bar.dart';
import '../widgets/rooster_actor.dart';
import '../widgets/settings_dialog.dart';

/// Lane width the landscape layout is tuned for. Portrait derives its own from
/// the viewport, see `build`.
const double kLaneWidthLandscape = 122;

/// Road space reserved for the bottom control panel. Portrait stacks the same
/// controls into three rows instead of one, so it needs more room.
const double kBottomPanelLandscape = 118;
const double kBottomPanelPortrait = 224;

class _LaneTraffic {
  final bool hasCar;
  final double phase;
  final double speed;
  final int assetIndex;
  const _LaneTraffic(this.hasCar, this.phase, this.speed, this.assetIndex);
}

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.read<GameController>();
    return ChangeNotifierProvider(
      create: (_) => RoundController(game),
      child: const _GameView(),
    );
  }
}

class _GameView extends StatefulWidget {
  const _GameView();

  @override
  State<_GameView> createState() => _GameViewState();
}

class _GameViewState extends State<_GameView> with TickerProviderStateMixin {
  late final AnimationController _jump;
  late final AnimationController _shake;
  late final AnimationController _traffic;
  late final AnimationController _flip;
  late final AnimationController _drop; // barrier drop on landing
  late final AnimationController _death; // feather burst / dead scale
  late final AnimationController _carRun; // crash car driving over the rooster
  late final AnimationController _rewind; // camera fly-back to start

  RoosterMode _mode = RoosterMode.idle;
  int _targetStep = 0;
  int _carAssetIndex = 0;
  String get _carAsset => AppAssets.cars[_carAssetIndex];
  final math.Random _rng = math.Random();
  LevelUpResult? _pendingLevelUp;
  late final List<_LaneTraffic> _laneTraffic;
  // When the rooster hops onto a lane that already has a car: if the car is
  // still near the top it decelerates and parks at the barrier; if it has
  // already driven far it accelerates off the screen before the rooster lands.
  int _departLane = -1;
  double _departStartTt = 0;
  double _departStopTt = 0;
  bool _departStops = false;
  int _departAsset = 0;
  // Cars parked at the barrier on lanes the rooster has crossed. lane -> asset.
  final Map<int, int> _parkedCars = {};
  // Traffic cycle position that corresponds to a car parked at the barrier
  // (updated from the current geometry each build).
  double _parkTt = 0.4;
  // On death: the car already on the lane (if any) accelerates off the screen
  // (it "flees"), while a separate crash car drives in from the top edge and
  // runs the rooster over.
  bool _fleeing = false;
  double _fleeStartTt = 0;
  int _fleeAsset = 0;
  int _flipLane = -1;
  int _dropLane = -1;

  // Camera fly-back state.
  bool _rewinding = false;
  double _rewindFrom = 0;
  // True for the whole death sequence (rooster pinned to the lane it died on).
  bool _crashing = false;

  // Win banner overlay.
  bool _winBanner = false;
  int _winAmount = 0;
  double _winMultiplier = 1;

  // Animated "Level Up" banner at the top of the screen.
  LevelUpResult? _levelUp;

  // Transient top notice banner (e.g. "Not enough coins!").
  String? _notice;
  int _noticeId = 0;

  DateTime? _nextCarPassAt;

  RoundController get round =>
      Provider.of<RoundController>(context, listen: false);

  @override
  void initState() {
    super.initState();
    _jump = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _traffic = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 600),
    )..repeat();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _drop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _death = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _carRun = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _rewind = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    final rng = math.Random(7);
    _laneTraffic = List<_LaneTraffic>.generate(60, (i) {
      return _LaneTraffic(
        // Only ~28% of lanes carry traffic so the road doesn't feel packed.
        rng.nextDouble() < 0.28,
        rng.nextDouble(),
        // Traversal time in seconds — a wide spread so lanes clearly differ in
        // speed (fast ~1.1s, slow ~4.5s).
        1.1 + rng.nextDouble() * 3.4,
        rng.nextInt(AppAssets.cars.length),
      );
    });
    _traffic.addListener(_onTrafficSoundTick);
  }

  /// Random passing-car sound. Quiet and ambient, firing every 5-15 seconds.
  void _onTrafficSoundTick() {
    if (!mounted || _crashing || _rewinding) return;
    final now = DateTime.now();
    if (_nextCarPassAt == null) {
      // Seed the first gap so we don't fire on the very first frame.
      _nextCarPassAt =
          now.add(Duration(milliseconds: 2000 + _rng.nextInt(2000)));
      return;
    }
    if (now.isBefore(_nextCarPassAt!)) return;
    // Schedule the next pass a random 5-15 seconds away.
    _nextCarPassAt =
        now.add(Duration(milliseconds: 5000 + _rng.nextInt(10000)));
    AudioService.instance.playSfx(
      _rng.nextBool() ? AppSounds.carPass01 : AppSounds.carPass02,
      volume: 0.16,
    );
  }

  @override
  void dispose() {
    _traffic.removeListener(_onTrafficSoundTick);
    AudioService.instance.stopAllSfx();
    _jump.dispose();
    _shake.dispose();
    _traffic.dispose();
    _flip.dispose();
    _drop.dispose();
    _death.dispose();
    _carRun.dispose();
    _rewind.dispose();
    super.dispose();
  }

  // --- Actions ----------------------------------------------------------
  void _onGo() {
    if (_jump.isAnimating || _rewinding || _winBanner || _crashing) return;
    final r = round;
    if (r.status == RoundStatus.idle ||
        r.status == RoundStatus.crashed ||
        r.status == RoundStatus.cashedOut) {
      if (!r.start()) {
        _toast('Not enough coins!');
        return;
      }
    }
    if (r.status != RoundStatus.waiting) return;
    _startJump();
  }

  void _startJump() {
    final r = round;
    final game = context.read<GameController>();
    final survive = r.beginJump();
    final lvl = game.addXp(5);
    if (lvl != null) _pendingLevelUp = lvl;

    _targetStep = r.step + 1;
    _carAssetIndex = _rng.nextInt(AppAssets.cars.length);
    // On a safe hop, if the target lane already has a car: park it at the
    // barrier when it's still above it, otherwise let it speed off the screen
    // before the rooster lands. On a crash the crash car is the danger.
    final cfg = _laneTraffic[_targetStep % _laneTraffic.length];
    if (survive && cfg.hasCar) {
      final t = _traffic.value * 600.0;
      final tt0 = ((t / cfg.speed) + cfg.phase) % 1.0;
      _departLane = _targetStep;
      _departStartTt = tt0;
      _departAsset = cfg.assetIndex;
      _departStops = tt0 < _parkTt - 0.03; // still above the barrier -> park
      _departStopTt = _parkTt;
    } else {
      _departLane = -1;
      _departStops = false;
    }
    AudioService.instance.playSfx(AppSounds.roosterJump, volume: 0.5);
    HapticsService.instance.light();
    setState(() {
      _mode = RoosterMode.jump;
    });
    _jump.forward(from: 0).whenComplete(() {
      r.resolveJump();
      if (r.status == RoundStatus.crashed) {
        _onCrash();
      } else {
        final passed = r.step - 1;
        final parked = _departLane == r.step && _departStops;
        // A parked car stays beside the barrier on the lane we just crossed.
        if (parked) {
          _parkedCars[r.step] = _departAsset;
          AudioService.instance.playSfx(AppSounds.carStop, volume: 0.5);
          HapticsService.instance.selection();
        }
        setState(() {
          _mode = RoosterMode.idle;
          _departLane = -1; // departing car has finished its run
          _departStops = false;
          _flipLane = passed >= 1 ? passed : -1;
          _dropLane = r.step; // barrier on the new lane drops in
        });
        if (_flipLane >= 1) _flip.forward(from: 0);
        _drop.forward(from: 0);
        if (_pendingLevelUp != null) _showLevelUp();
        if (r.status == RoundStatus.cashedOut) {
          _showWin();
        }
      }
    });
  }

  void _onCrash() {
    // A car drives down the lane and runs the rooster over. The rooster flips
    // to the knocked-out pose at the moment of impact, then feathers burst.
    // After a beat the camera flies back to the start and it respawns.
    // The car already on the death lane (if any) accelerates off the screen,
    // and a separate crash car drives in from the top.
    final cfg = _laneTraffic[_targetStep % _laneTraffic.length];
    if (cfg.hasCar) {
      _fleeing = true;
      _fleeStartTt = ((_traffic.value * 600.0 / cfg.speed) + cfg.phase) % 1.0;
      _fleeAsset = cfg.assetIndex;
    } else {
      _fleeing = false;
    }
    _carAssetIndex = _rng.nextInt(AppAssets.cars.length); // the crash car
    _crashing = true;
    setState(() {
      _mode = RoosterMode.idle; // alive for the instant before impact
    });
    _carRun.forward(from: 0);
    // Impact moment (crash car reaches the rooster).
    Future.delayed(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      AudioService.instance.playSfx(AppSounds.roosterDead, volume: 0.65);
      HapticsService.instance.heavy();
      setState(() => _mode = RoosterMode.dead);
      _shake.forward(from: 0);
      _death.forward(from: 0);
    });
    Future.delayed(const Duration(milliseconds: 1050), () {
      if (mounted) _startRewind(_targetStep.toDouble());
    });
  }

  /// Resets the round first (clearing the gold coins and barriers), then flies
  /// the camera back from [from] to the start over the already-reset road.
  void _startRewind(double from) {
    round.reset();
    if (!_traffic.isAnimating) _traffic.repeat();
    setState(() {
      _crashing = false;
      _rewinding = true;
      _rewindFrom = from;
      _mode = RoosterMode.idle; // respawned rooster rides back to the start
      _fleeing = false;
      _departLane = -1;
      _departStops = false;
      _parkedCars.clear();
      _flipLane = -1;
      _dropLane = -1;
    });
    _rewind.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _rewinding = false);
    });
  }

  void _onCashOut() {
    final r = round;
    if (!r.canCashOut) return;
    r.cashOut();
    if (_pendingLevelUp != null) _showLevelUp();
    _showWin();
  }

  void _showWin() {
    final r = round;
    HapticsService.instance.medium();
    setState(() {
      _winBanner = true;
      _winAmount = r.lastWin;
      _winMultiplier = r.currentMultiplier;
    });
    // The banner plays for ~2s, then the camera flies back and the level
    // restarts.
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted && _winBanner) _finishWin();
    });
  }

  void _finishWin() {
    if (!_winBanner) return;
    final from = round.step.toDouble();
    setState(() => _winBanner = false);
    _startRewind(from);
  }

  void _showLevelUp() {
    final lvl = _pendingLevelUp;
    _pendingLevelUp = null;
    if (lvl == null) return;
    HapticsService.instance.medium();
    setState(() => _levelUp = lvl);
    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted && _levelUp == lvl) setState(() => _levelUp = null);
    });
  }

  void _toast(String msg) {
    final id = ++_noticeId;
    HapticsService.instance.selection();
    setState(() => _notice = msg);
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted && _noticeId == id) setState(() => _notice = null);
    });
  }

  // --- Build ------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    final r = context.watch<RoundController>();
    final skin = Skins.byId(game.activeSkin);
    final config = DifficultyConfig.of(game.difficulty);

    return Scaffold(
      backgroundColor: AppColors.asphalt,
      body: LayoutBuilder(
        builder: (context, c) {
          final size = c.biggest;
          final portrait = size.height > size.width;
          final roadHeight = size.height -
              (portrait ? kBottomPanelPortrait : kBottomPanelLandscape);
          final centerY = roadHeight * 0.64;
          // Portrait splits the width into a sidewalk plus two and a half lanes,
          // which is as much road as fits while still leaving the rooster room
          // to stand on the sidewalk before the first hop.
          final laneWidth = portrait
              ? (size.width / 3.55).clamp(92.0, 148.0)
              : kLaneWidthLandscape;
          // Landscape has width to spare, so its sidewalks scale with how deep
          // the road looks instead.
          final sidewalkW = portrait
              ? laneWidth * 1.05
              : (roadHeight * 0.5).clamp(150.0, 240.0);
          final lanes = config.lanes;
          final multipliers = config.laneMultipliers;
          final step = r.step;

          final mh = laneWidth * 0.76; // grey manholes
          final coinSz = mh * 0.84; // gold coins a touch smaller than manholes
          // The rooster sprite stands in the lower part of its frame, so its
          // visible body is a bit below the box centre. Drop the manholes by
          // that amount so it visually lands right on them.
          final manholeDy = laneWidth * 0.1;
          final manholeTop = centerY - mh / 2 + manholeDy;
          final carW = laneWidth * 0.62;
          final carH = carW * 1.6;
          final roosterSz = laneWidth * 0.96;
          final barrierW = laneWidth * 0.86;
          final barrierH = barrierW * 0.52; // matches the barrier artwork
          // The barrier sits just above the manhole.
          final barrierY = manholeTop + 12 - barrierH;
          final parkedCarY = barrierY - carH * 0.5; // car stopped at barrier
          final range = roadHeight + 2 * carH;
          _parkTt = (parkedCarY + carH) / range;
          // How high the hop arcs. Portrait roads are far deeper than they are
          // wide, so cap the arc against the lane width to keep it in proportion
          // with the distance actually travelled.
          final hop = math.min(roadHeight * 0.34, laneWidth * 1.1);
          final badgeMul = config.multiplierForStep(step == 0 ? 1 : step);

          // The camera is static until the rooster reaches this cell, then it
          // follows (rooster held on that cell), so no grey edge shows. Portrait
          // holds it a cell earlier to keep the bird near the middle.
          final holdLane = portrait ? 1.5 : 2.0;

          double roosterWorldX(double s) =>
              sidewalkW + (s - 0.5) * laneWidth;
          final anchorScreen = roosterWorldX(holdLane);
          double camStepNow() {
            if (_rewinding) {
              final t = Curves.easeInOut.transform(_rewind.value);
              return _rewindFrom * (1 - t);
            }
            // While hopping, follow the arc; once it finishes hold the rooster
            // on the lane it landed on (no one-frame snap back to the old cell).
            if (_mode == RoosterMode.jump) {
              return _jump.isAnimating
                  ? (_targetStep - 1) + _jump.value
                  : _targetStep.toDouble();
            }
            // Through the whole death sequence the rooster stays pinned to the
            // lane it died on, not the (un-incremented) round step.
            if (_crashing) return _targetStep.toDouble();
            return step.toDouble();
          }

          // The drawn world spans the start sidewalk, all lanes and the finish
          // sidewalk. Stop the camera so its right edge never scrolls past the
          // finish sidewalk, otherwise bare grey asphalt shows beyond the level.
          final worldWidth = 2 * sidewalkW + lanes * laneWidth;
          final minOff = math.min(0.0, size.width - worldWidth);
          double offsetFor(double cs) {
            final raw =
                cs <= holdLane ? 0.0 : anchorScreen - roosterWorldX(cs);
            return raw < minOff ? minOff : raw;
          }

          double anchorXFor(double cs) => offsetFor(cs) + roosterWorldX(cs);

          final roosterWidget = SizedBox(
            width: roosterSz,
            height: roosterSz,
            child:
                RoosterActor(mode: _mode, skin: skin, jumpDurationMs: 320),
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              Container(color: AppColors.asphalt),
              AnimatedBuilder(
                animation: _shake,
                builder: (context, child) {
                  final dx = _shake.isAnimating
                      ? math.sin(_shake.value * math.pi * 8) *
                          7 *
                          (1 - _shake.value)
                      : 0.0;
                  return Transform.translate(
                      offset: Offset(dx, 0), child: child);
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1) BASE: road, sidewalks, manholes, gold coins, badges.
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_jump, _flip, _rewind]),
                        builder: (context, _) {
                          final cs = camStepNow();
                          final off = offsetFor(cs);
                          final children = <Widget>[
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _RoadDashPainter(
                                  worldOffset: off,
                                  sidewalkW: sidewalkW,
                                  laneWidth: laneWidth,
                                  lanes: lanes,
                                ),
                              ),
                            ),
                          ];
                          final sideRight = off + sidewalkW;
                          if (sideRight > 0) {
                            children.add(Positioned(
                              left: -600,
                              top: 0,
                              bottom: 0,
                              width: sideRight + 600,
                              child: Container(color: AppColors.sidewalk),
                            ));
                            children.add(Positioned(
                              left: off,
                              top: 0,
                              bottom: 0,
                              width: sidewalkW,
                              // Fitted across rather than cropped to fill: a
                              // portrait strip is so much narrower than the
                              // artwork that cover would zoom past the verge
                              // and the kerb entirely. The art is baked as a
                              // mirrored tile so repeating it costs no seam.
                              child: Image.asset(AppAssets.bgStart,
                                  fit: BoxFit.fitWidth,
                                  repeat: ImageRepeat.repeatY,
                                  alignment: Alignment.topCenter),
                            ));
                          }
                          final finishLeft =
                              off + sidewalkW + lanes * laneWidth;
                          if (finishLeft < size.width) {
                            children.add(Positioned(
                              left: finishLeft,
                              top: 0,
                              bottom: 0,
                              width: sidewalkW,
                              child: Image.asset(AppAssets.bgEnd,
                                  fit: BoxFit.fitWidth,
                                  repeat: ImageRepeat.repeatY,
                                  alignment: Alignment.topCenter),
                            ));
                          }
                          for (var i = 1; i <= lanes; i++) {
                            if (i == step && _mode != RoosterMode.dead) {
                              continue;
                            }
                            // No manhole under the knocked-out rooster either.
                            if (_mode == RoosterMode.dead &&
                                i == _targetStep) {
                              continue;
                            }
                            final cx =
                                off + sidewalkW + (i - 0.5) * laneWidth;
                            if (cx < -laneWidth ||
                                cx > size.width + laneWidth) {
                              continue;
                            }
                            if (i < step) {
                              Widget coin = Image.asset(AppAssets.hatchGold,
                                  fit: BoxFit.contain);
                              if (i == _flipLane && _flip.value < 1.0) {
                                final ang = (1 - _flip.value) * math.pi;
                                coin = Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0015)
                                    ..rotateY(ang),
                                  child: coin,
                                );
                              }
                              children.add(Positioned(
                                left: cx - coinSz / 2,
                                top: manholeTop + (mh - coinSz) / 2,
                                width: coinSz,
                                height: coinSz,
                                child: coin,
                              ));
                            } else {
                              // Manholes ahead: multiplier printed on the lid,
                              // with just enough falloff with distance to give
                              // the road depth without looking half-rendered.
                              final dist = i - step;
                              final opacity =
                                  (1.0 - (dist - 1) * 0.05).clamp(0.78, 1.0);
                              children.add(Positioned(
                                left: cx - mh / 2,
                                top: manholeTop,
                                width: mh,
                                height: mh,
                                child: Opacity(
                                  opacity: opacity,
                                  child: _Manhole(
                                    size: mh,
                                    label:
                                        '${multipliers[i - 1].toStringAsFixed(2)}x',
                                  ),
                                ),
                              ));
                            }
                          }
                          return Stack(
                              clipBehavior: Clip.none, children: children);
                        },
                      ),
                    ),
                    // 2) TRAFFIC: moving cars. Lanes ahead loop continuously.
                    // The lane the rooster just landed on keeps its current car
                    // until it drives off the bottom, so nothing ever pops out
                    // of existence mid-road.
                    AnimatedBuilder(
                      animation: Listenable.merge([_jump, _traffic, _rewind]),
                      builder: (context, _) {
                        final cs = camStepNow();
                        final off = offsetFor(cs);
                        final t = _traffic.value * 600.0;
                        final cars = <Widget>[];
                        for (var i = 1; i <= lanes; i++) {
                          final laneX =
                              off + sidewalkW + (i - 0.5) * laneWidth;
                          double tt;
                          if (i == _departLane) {
                            if (_departStops) {
                              // Decelerate to a stop right at the barrier.
                              final p = Curves.easeOut.transform(_jump.value);
                              tt = _departStartTt +
                                  (_departStopTt - _departStartTt) * p;
                            } else {
                              // Accelerate hard and exit before the rooster
                              // lands.
                              final p = Curves.easeIn.transform(
                                  (_jump.value * 1.6).clamp(0.0, 1.0));
                              tt = _departStartTt + (1 - _departStartTt) * p;
                              if (tt >= 1.0) continue; // already gone
                            }
                          } else {
                            if (i <= step) {
                              continue; // current/passed: no traffic
                            }
                            // During death the death-lane car is drawn by the
                            // crash layer (it flees there), so hide the loop.
                            if (_crashing && i == _targetStep) {
                              continue;
                            }
                            final cfg =
                                _laneTraffic[i % _laneTraffic.length];
                            if (!cfg.hasCar) continue;
                            tt = ((t / cfg.speed) + cfg.phase) % 1.0;
                          }
                          if (laneX < -carW || laneX > size.width + carW) {
                            continue;
                          }
                          final asset = i == _departLane
                              ? AppAssets.cars[_departAsset]
                              : AppAssets.cars[
                                  _laneTraffic[i % _laneTraffic.length]
                                      .assetIndex];
                          final y = tt * (roadHeight + 2 * carH) - carH;
                          cars.add(Positioned(
                            left: laneX - carW / 2,
                            top: y,
                            width: carW,
                            height: carH,
                            child: RepaintBoundary(
                              child: _CarSprite(
                                asset: asset,
                                cacheWidth: carW.round(),
                              ),
                            ),
                          ));
                        }
                        return Stack(clipBehavior: Clip.none, children: cars);
                      },
                    ),
                    // 3) PARKED cars: stopped at the barrier on crossed lanes.
                    AnimatedBuilder(
                      animation: Listenable.merge([_jump, _rewind]),
                      builder: (context, _) {
                        if (_parkedCars.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final cs = camStepNow();
                        final off = offsetFor(cs);
                        final children = <Widget>[];
                        _parkedCars.forEach((lane, asset) {
                          final cx =
                              off + sidewalkW + (lane - 0.5) * laneWidth;
                          if (cx < -carW || cx > size.width + carW) return;
                          children.add(Positioned(
                            left: cx - carW / 2,
                            top: parkedCarY,
                            width: carW,
                            height: carH,
                            child: _CarSprite(
                                asset: AppAssets.cars[asset],
                                cacheWidth: carW.round()),
                          ));
                        });
                        return Stack(
                            clipBehavior: Clip.none, children: children);
                      },
                    ),
                    // 4) BARRIERS (drawn above the cars), incl. drop animation.
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_jump, _drop, _rewind]),
                        builder: (context, _) {
                          final cs = camStepNow();
                          final off = offsetFor(cs);
                          final children = <Widget>[];
                          for (var i = 1; i <= step; i++) {
                            final cx =
                                off + sidewalkW + (i - 0.5) * laneWidth;
                            if (cx < -laneWidth ||
                                cx > size.width + laneWidth) {
                              continue;
                            }
                            double dy = 0;
                            if (i == _dropLane && _drop.value < 1.0) {
                              final e =
                                  Curves.bounceOut.transform(_drop.value);
                              dy = -(barrierH + 70) * (1 - e);
                            }
                            children.add(Positioned(
                              left: cx - barrierW / 2,
                              top: barrierY + dy,
                              width: barrierW,
                              height: barrierH,
                              child: _Barrier(
                                  width: barrierW, height: barrierH),
                            ));
                          }
                          return Stack(
                              clipBehavior: Clip.none, children: children);
                        },
                      ),
                    ),
                    // 5) ROOSTER (+ shadow + feather burst).
                    AnimatedBuilder(
                      animation: Listenable.merge([_jump, _death, _rewind]),
                      builder: (context, _) {
                        // During the fly-back the camera moves over the road on
                        // its own; the rooster is parked at the START world
                        // position, so it slides into view exactly as the camera
                        // reaches the start (no riding, no late pop-in).
                        final cs = camStepNow();
                        final anchor = _rewinding
                            ? offsetFor(cs) + roosterWorldX(0)
                            : anchorXFor(cs);
                        final jumpV = _mode == RoosterMode.jump
                            ? math.sin(_jump.value * math.pi) * hop
                            : 0.0;
                        final dead = _mode == RoosterMode.dead;
                        final featherScale = 0.4 + _death.value * 1.0;
                        final featherOpacity = dead
                            ? (1.0 - (_death.value - 0.6).clamp(0.0, 0.4) / 0.4)
                            : 0.0;
                        final shadowD = roosterSz * 0.4; // round ground shadow
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Ground shadow under the rooster.
                            Positioned(
                              left: anchor - shadowD / 2,
                              top: centerY + roosterSz * 0.16 - jumpV * 0.12,
                              width: shadowD,
                              height: shadowD,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black
                                      .withValues(alpha: dead ? 0.18 : 0.28),
                                ),
                              ),
                            ),
                            if (dead)
                              Positioned(
                                left: anchor - roosterSz * featherScale * 0.7,
                                top: centerY - roosterSz * featherScale * 0.55,
                                width: roosterSz * featherScale * 1.4,
                                height: roosterSz * featherScale * 1.4,
                                child: Opacity(
                                  opacity: featherOpacity.clamp(0.0, 1.0),
                                  child: Image.asset(AppAssets.feathers,
                                      fit: BoxFit.contain),
                                ),
                              ),
                            Positioned(
                              left: anchor - roosterSz / 2,
                              top: centerY - roosterSz / 2 - jumpV,
                              width: roosterSz,
                              height: roosterSz,
                              child: dead
                                  ? Transform.scale(
                                      scale: 0.9 + 0.1 * _death.value,
                                      child: roosterWidget,
                                    )
                                  : roosterWidget,
                            ),
                          ],
                        );
                      },
                    ),
                    // 5b) CURRENT multiplier badge. It belongs to the lane the
                    // rooster is standing on (it does NOT follow the hop); it
                    // pops in once the rooster has landed on the new cell.
                    AnimatedBuilder(
                      animation: Listenable.merge([_jump, _drop, _rewind]),
                      builder: (context, _) {
                        if (_rewinding ||
                            _crashing ||
                            _mode == RoosterMode.dead ||
                            _mode == RoosterMode.jump ||
                            r.status == RoundStatus.idle) {
                          return const SizedBox.shrink();
                        }
                        final cs = camStepNow();
                        final off = offsetFor(cs);
                        // At the very start the rooster stands on the sidewalk;
                        // otherwise the badge sits on its current road cell.
                        final badgeX = step == 0
                            ? anchorXFor(cs)
                            : off + sidewalkW + (step - 0.5) * laneWidth;
                        double scale = 1.0;
                        if (step > 0 &&
                            step == _dropLane &&
                            _drop.value < 1.0) {
                          scale = Curves.easeOutBack
                              .transform(_drop.value)
                              .clamp(0.0, 1.15);
                        }
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _MultiplierBadge(
                              left: badgeX - laneWidth * 0.4,
                              top: centerY + roosterSz * 0.34,
                              width: laneWidth * 0.8,
                              value: badgeMul,
                              current: true,
                              scale: scale,
                            ),
                          ],
                        );
                      },
                    ),
                    // 6) DEATH cars: the car already on the lane flees off the
                    // bottom (accelerating), while the crash car drives in from
                    // the top edge and runs the rooster over.
                    AnimatedBuilder(
                      animation: Listenable.merge([_carRun, _rewind]),
                      builder: (context, _) {
                        if (!_crashing) return const SizedBox.shrink();
                        final cs = camStepNow();
                        final off = offsetFor(cs);
                        final cx = off +
                            sidewalkW +
                            (_targetStep - 0.5) * laneWidth;
                        final children = <Widget>[];
                        // Fleeing car: accelerates hard and exits the bottom.
                        if (_fleeing) {
                          final p = Curves.easeIn.transform(
                              (_carRun.value * 1.8).clamp(0.0, 1.0));
                          final tt = _fleeStartTt + (1 - _fleeStartTt) * p;
                          if (tt < 1.0) {
                            final y = tt * range - carH;
                            children.add(Positioned(
                              left: cx - carW / 2,
                              top: y,
                              width: carW,
                              height: carH,
                              child: _CarSprite(
                                  asset: AppAssets.cars[_fleeAsset],
                                  cacheWidth: carW.round()),
                            ));
                          }
                        }
                        // Crash car: enters from the top and drives over.
                        final y = -carH + _carRun.value * range;
                        children.add(Positioned(
                          left: cx - carW / 2,
                          top: y,
                          width: carW,
                          height: carH,
                          child: _CarSprite(
                              asset: _carAsset, cacheWidth: carW.round()),
                        ));
                        return Stack(
                            clipBehavior: Clip.none, children: children);
                      },
                    ),
                  ],
                ),
              ),
              _buildTopBar(context, game, portrait),
              _buildBottomPanel(context, game, r, portrait),
              if (_winBanner) _buildWinBanner(),
              if (_levelUp != null)
                _LevelUpBanner(key: ValueKey(_levelUp), result: _levelUp!),
              if (_notice != null)
                _NoticeBanner(key: ValueKey(_noticeId), message: _notice!),
            ],
          );
        },
      ),
    );
  }

  Widget _buildWinBanner() {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finishWin,
        child: Container(
          color: Colors.black.withValues(alpha: 0.25),
          alignment: Alignment.topCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 56),
              child: _WinPopup(
                amount: _winAmount,
                multiplier: _winMultiplier,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, GameController game, bool portrait) {
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RoundIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  _RoundIconButton(
                    icon: Icons.help_outline,
                    // A portrait row has no width to spare for the caption.
                    label: portrait ? null : 'How to play?',
                    onTap: () => _showHowToPlay(context),
                  ),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    icon: Icons.settings_outlined,
                    onTap: () => showSettingsDialog(context),
                  ),
                ],
              ),
              // Grouped and flexible so the balances shrink on a narrow bar
              // instead of pushing themselves off the edge.
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                        child: CurrencyPill.coins(formatNumber(game.coins))),
                    const SizedBox(width: 8),
                    Flexible(
                        child: CurrencyPill.tokens(formatNumber(game.tokens))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel(BuildContext context, GameController game,
      RoundController r, bool portrait) {
    final inRound = r.isActive || _rewinding || _crashing;
    // Only on screen once there is something to bank, which leaves the whole
    // strip to the one button that matters before a round starts. Keyed off the
    // banked lane rather than canCashOut so it does not blink out of existence
    // for the length of every hop.
    final showCashOut = r.isActive && r.step >= 1;
    final cashOut = _CashOutButton(
      enabled: r.canCashOut && !_rewinding,
      amount: r.currentWin.round(),
      onTap: _onCashOut,
    );
    final go = _GoButton(
        starting: r.status == RoundStatus.idle,
        onTap: (_jump.isAnimating || _rewinding || _winBanner || _crashing)
            ? null
            : _onGo);

    // Landscape fits everything on one row. Portrait stacks the bet, the
    // difficulty and the two action buttons, which also puts GO under the
    // player's thumb. Keep this in sync with kBottomPanelPortrait.
    final Widget controls = portrait
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BetControls(enabled: !inRound, maxWidth: double.infinity),
              const SizedBox(height: 8),
              _DifficultySelector(enabled: !inRound),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (showCashOut) ...[
                    Expanded(child: cashOut),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: go),
                ],
              ),
            ],
          )
        : Row(
            children: [
              _BetControls(enabled: !inRound, maxWidth: 230),
              const SizedBox(width: 14),
              Expanded(child: _DifficultySelector(enabled: !inRound)),
              const SizedBox(width: 14),
              if (showCashOut) ...[
                cashOut,
                const SizedBox(width: 10),
              ],
              go,
            ],
          );

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: SafeArea(top: false, child: controls),
      ),
    );
  }

  void _showHowToPlay(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.panel,
        title: Text('How to play', style: AppTheme.title(20)),
        content: Text(
          'Set your bet and difficulty, then press GO to hop the rooster one '
          'lane forward — every lane raises your multiplier. Cash out any time '
          'to bank your coins. If a car clips the rooster you lose the bet. A '
          'higher difficulty means bigger multipliers but far more risk.',
          style: AppTheme.title(14,
              color: AppColors.textMuted, weight: FontWeight.w400),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Got it',
                style: AppTheme.title(15, color: AppColors.green)),
          ),
        ],
      ),
    );
  }
}

// --- World helpers -----------------------------------------------------

/// A multiplier pill below a manhole (or the rooster).
class _MultiplierBadge extends StatelessWidget {
  const _MultiplierBadge({
    required this.left,
    required this.top,
    required this.width,
    required this.value,
    required this.current,
    this.scale = 1.0,
  });

  final double left;
  final double top;
  final double width;
  final double value;
  final bool current;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      width: width,
      child: Center(
        child: Transform.scale(
          scale: scale,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: current ? AppColors.green : AppColors.panel,
              borderRadius: BorderRadius.circular(7),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black54, blurRadius: 4, offset: Offset(0, 2)),
              ],
            ),
            child: Text(
              '${value.toStringAsFixed(2)}x',
              style: AppTheme.title(14, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

/// A manhole lid with the lane multiplier printed across its centre.
class _Manhole extends StatelessWidget {
  const _Manhole({required this.size, required this.label});
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Image.asset(AppAssets.hatchDefault,
            fit: BoxFit.contain, cacheWidth: size.round()),
        // Straight onto the lid, in the clear band the slots leave across its
        // middle. Only a tight shadow for legibility — anything more reads as a
        // plate stuck on top of the manhole rather than a number stamped in it.
        Text(
          label,
          style: AppTheme.title(size * 0.2, color: const Color(0xFFDEDEDE))
              .copyWith(shadows: const [
            Shadow(color: Colors.black38, blurRadius: 2, offset: Offset(0, 1)),
          ]),
        ),
      ],
    );
  }
}

/// A vehicle sprite with a soft ground shadow.
class _CarSprite extends StatelessWidget {
  const _CarSprite({required this.asset, this.cacheWidth});
  final String asset;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            widthFactor: 0.8,
            heightFactor: 0.16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: const BorderRadius.all(Radius.circular(40)),
              ),
            ),
          ),
        ),
        Image.asset(asset, fit: BoxFit.contain, cacheWidth: cacheWidth),
      ],
    );
  }
}

/// The road barrier that closes off a lane the rooster has crossed.
class _Barrier extends StatelessWidget {
  const _Barrier({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      // The barrier artwork already carries its own drop shadow.
      child: Image.asset(AppAssets.barrier,
          fit: BoxFit.contain, cacheWidth: width.round()),
    );
  }
}

/// Draws dashed lane dividers in screen space (only what is visible).
class _RoadDashPainter extends CustomPainter {
  _RoadDashPainter({
    required this.worldOffset,
    required this.sidewalkW,
    required this.laneWidth,
    required this.lanes,
  });

  final double worldOffset;
  final double sidewalkW;
  final double laneWidth;
  final int lanes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const dash = 16.0;
    const gap = 16.0;
    for (var i = 0; i <= lanes; i++) {
      final x = worldOffset + sidewalkW + i * laneWidth;
      if (x < 0 || x > size.width) continue;
      double y = 0;
      while (y < size.height) {
        canvas.drawLine(Offset(x, y), Offset(x, y + dash), paint);
        y += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoadDashPainter oldDelegate) =>
      oldDelegate.worldOffset != worldOffset ||
      oldDelegate.laneWidth != laneWidth ||
      oldDelegate.sidewalkW != sidewalkW ||
      oldDelegate.lanes != lanes;
}

// --- Bottom panel widgets ----------------------------------------------

class _BetControls extends StatelessWidget {
  const _BetControls({required this.enabled, required this.maxWidth});
  final bool enabled;

  /// Landscape shares one row with the difficulty track and the actions, so it
  /// caps this block; portrait stacks them and lets it span the panel.
  final double maxWidth;

  static const List<int> _chips = [100, 500, 1000, 5000];

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        // Both rows span the block, so the bet track and the chips under it line
        // up on the same edges instead of staggering around a centre line.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // MIN  [bet]  MAX, all inside one inset track.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.road,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                _edgeBtn('MIN',
                    enabled ? () => game.setBet(GameController.minBet) : null),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatNumber(game.bet),
                          style: AppTheme.title(16)),
                    ),
                  ),
                ),
                _edgeBtn('MAX', enabled ? game.setMaxBet : null),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final c in _chips)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _chip(c, enabled ? () => game.setBet(c) : null),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _edgeBtn(String label, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.panelLight,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: AppTheme.title(11,
                color: onTap == null
                    ? AppColors.textMuted
                    : AppColors.textPrimary)),
      ),
    );
  }

  Widget _chip(int value, VoidCallback? onTap) {
    final label = value >= 1000 ? '${value ~/ 1000}K' : '$value';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.panelLight,
          borderRadius: BorderRadius.circular(8),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: AppTheme.title(12)),
              const SizedBox(width: 4),
              const CoinIcon(size: 13),
            ],
          ),
        ),
      ),
    );
  }
}

class _DifficultySelector extends StatelessWidget {
  const _DifficultySelector({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameController>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: 2,
                child: Text('Difficulty',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.title(13,
                        color: AppColors.textMuted, weight: FontWeight.w500)),
              ),
              const SizedBox(width: 8),
              // The longer label gets the bigger share: both only ever give way
              // on a panel too narrow to hold them, and this one has more to
              // lose. Flexible rather than Spacer-separated, or the row would
              // split evenly and clip a label that had room to spare.
              Flexible(
                flex: 5,
                child: Text('Chance of getting clipped',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTheme.title(13,
                        color: AppColors.textMuted, weight: FontWeight.w500)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // One inset track holding all four levels, the selected one raised out
        // of it — the harder the level, the further right it sits.
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.road,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              for (final d in Difficulty.values)
                Expanded(
                  child: GestureDetector(
                    onTap: enabled ? () => game.setDifficulty(d) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: game.difficulty == d
                            ? AppColors.panelLight
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      // Scaled rather than clipped, so "Hardcore" stays legible
                      // even when the panel is squeezed into a narrow landscape.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          DifficultyConfig.of(d).label,
                          style: AppTheme.title(13,
                              color: game.difficulty == d
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Height shared by the two panel actions, so they read as one control strip.
const double kActionHeight = 64;

class _CashOutButton extends StatelessWidget {
  const _CashOutButton({
    required this.enabled,
    required this.amount,
    required this.onTap,
  });

  final bool enabled;
  final int amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        height: kActionHeight,
        width: 128,
        decoration: BoxDecoration(
          color: enabled ? AppColors.gold : AppColors.panelLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Cash out',
                  style: AppTheme.title(15,
                      color: enabled ? Colors.black : AppColors.textMuted)),
              if (enabled)
                Text(formatNumber(amount),
                    style: AppTheme.title(13, color: Colors.black87)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one action the whole panel points at: starts the round, then hops.
class _GoButton extends StatelessWidget {
  const _GoButton({required this.onTap, required this.starting});
  final VoidCallback? onTap;

  /// True before the first hop, when the button starts a round rather than
  /// advancing one already in progress.
  final bool starting;

  @override
  Widget build(BuildContext context) {
    final live = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: kActionHeight,
        width: 168,
        decoration: BoxDecoration(
          color: live ? AppColors.green : AppColors.greenDark,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(starting ? 'Play' : 'Go',
              style: AppTheme.title(26, color: Colors.white)),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, this.label, this.onTap});
  final IconData icon;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: label == null ? 8 : 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.panel.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(label!, style: AppTheme.title(13)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The green "WIN!" popup shown on a successful cash-out.
class _WinPopup extends StatefulWidget {
  const _WinPopup({required this.amount, required this.multiplier});
  final int amount;
  final double multiplier;

  @override
  State<_WinPopup> createState() => _WinPopupState();
}

class _WinPopupState extends State<_WinPopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final entrance = Curves.elasticOut.transform((t / 0.3).clamp(0.0, 1.0));
        final scaleV = 0.6 + 0.4 * entrance;
        final countT =
            Curves.easeOut.transform(((t - 0.12) / 0.5).clamp(0.0, 1.0));
        final shown = (widget.amount * countT).round();
        final shineX = ((t - 0.2) / 0.5).clamp(0.0, 1.0);

        return Transform.scale(
          scale: scaleV,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Green card.
              Container(
                margin: const EdgeInsets.only(top: 18),
                width: 250,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(26, 34, 26, 20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF4ECB7B), Color(0xFF2F9E57)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                          color: const Color(0xFF8FE6AE), width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black45,
                            blurRadius: 14,
                            offset: Offset(0, 5)),
                      ],
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(formatNumber(shown),
                                style: AppTheme.title(36, color: Colors.white)),
                            const SizedBox(width: 8),
                            const CoinIcon(size: 30),
                          ],
                        ),
                        // Soft diagonal shine sweep.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Align(
                              alignment: Alignment(-1.6 + 3.2 * shineX, 0),
                              child: Transform.rotate(
                                angle: 0.4,
                                child: Container(
                                  width: 40,
                                  height: 220,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.white.withValues(alpha: 0),
                                        Colors.white.withValues(alpha: 0.3),
                                        Colors.white.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // WIN! pill straddling the top edge.
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 9),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD64A), Color(0xFFF2A81C)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black45,
                        blurRadius: 8,
                        offset: Offset(0, 3)),
                  ],
                ),
                child:
                    Text('WIN!', style: AppTheme.title(22, color: Colors.black)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Animated "Level Up" banner that slides in at the top of the screen and back
/// out, so it never covers the bottom HUD.
class _LevelUpBanner extends StatefulWidget {
  const _LevelUpBanner({super.key, required this.result});
  final LevelUpResult result;

  @override
  State<_LevelUpBanner> createState() => _LevelUpBannerState();
}

class _LevelUpBannerState extends State<_LevelUpBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // Slide/fade in (0-0.12), hold, slide/fade out (0.88-1).
        double appear;
        if (t < 0.12) {
          appear = Curves.easeOut.transform(t / 0.12);
        } else if (t > 0.88) {
          appear = Curves.easeIn.transform((1 - t) / 0.12);
        } else {
          appear = 1.0;
        }
        final dy = (1 - appear) * -70;
        return Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Opacity(
                opacity: appear.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFD64A), Color(0xFFF2A81C)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black54,
                            blurRadius: 12,
                            offset: Offset(0, 4)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.white24,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.arrow_upward,
                              color: Colors.black87, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'LEVEL UP!  ·  Level ${widget.result.newLevel}',
                                style: AppTheme.title(15, color: Colors.black)),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                    '+${formatNumber(widget.result.coinReward)}',
                                    style: AppTheme.title(13,
                                        color: Colors.black87)),
                                const SizedBox(width: 4),
                                const CoinIcon(size: 15),
                                if (widget.result.tokenReward > 0) ...[
                                  const SizedBox(width: 8),
                                  Text('+${widget.result.tokenReward}',
                                      style: AppTheme.title(13,
                                          color: Colors.black87)),
                                  const SizedBox(width: 4),
                                  const TokenIcon(
                                      size: 14, color: Color(0xFF1E7F8C)),
                                ],
                                if (widget.result.unlockedRoom != null) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                      'New street: ${widget.result.unlockedRoom!.name}',
                                      style: AppTheme.title(12,
                                          color: Colors.black87)),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Transient warning banner that slides in from the top (e.g. "Not enough
/// coins!"), styled like [_LevelUpBanner] but in a red warning theme.
class _NoticeBanner extends StatefulWidget {
  const _NoticeBanner({super.key, required this.message});
  final String message;

  @override
  State<_NoticeBanner> createState() => _NoticeBannerState();
}

class _NoticeBannerState extends State<_NoticeBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // Slide/fade in (0-0.16), hold, slide/fade out (0.84-1).
        double appear;
        if (t < 0.16) {
          appear = Curves.easeOut.transform(t / 0.16);
        } else if (t > 0.84) {
          appear = Curves.easeIn.transform((1 - t) / 0.16);
        } else {
          appear = 1.0;
        }
        final dy = (1 - appear) * -70;
        return Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Opacity(
                opacity: appear.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF8B72), AppColors.danger],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black54,
                            blurRadius: 12,
                            offset: Offset(0, 4)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.white24,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.warning_amber_rounded,
                              color: Colors.white, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          widget.message,
                          style: AppTheme.title(15, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
