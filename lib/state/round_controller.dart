import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../data/difficulty.dart';
import 'game_controller.dart';

enum RoundStatus { idle, jumping, waiting, crashed, cashedOut }

/// Logic for a single crash round.
///
/// The outcome is decided up-front by a provably-fair crash point computed from
/// HMAC-SHA256(server_seed, "client_seed:nonce"). The player keeps advancing
/// lane by lane; a hop onto the next lane succeeds only while that lane's
/// cash-out multiplier is still <= the crash point. As soon as the next lane's
/// multiplier exceeds it, the rooster gets hit.
class RoundController extends ChangeNotifier {
  RoundController(this.game) {
    _clientSeed = _randomHex(16);
  }

  final GameController game;
  final math.Random _rng = math.Random();

  RoundStatus status = RoundStatus.idle;
  int step = 0;
  int betAmount = 0;
  DifficultyConfig config = DifficultyConfig.of(Difficulty.medium);
  double currentMultiplier = 1.0;
  int lastWin = 0;

  // Provably-fair state.
  late String _clientSeed;
  String _serverSeed = '';
  int _nonce = 0;
  double crashPoint = 1.0;

  bool _pendingSurvive = false;

  bool get isActive =>
      status == RoundStatus.waiting || status == RoundStatus.jumping;
  bool get canCashOut => status == RoundStatus.waiting && step >= 1;
  double get currentWin => betAmount * currentMultiplier;
  double nextMultiplier() => config.multiplierForStep(step + 1);
  bool get reachedEnd => step >= config.lanes;

  String get serverSeed => _serverSeed;
  String get clientSeed => _clientSeed;
  int get nonce => _nonce;

  /// Places the bet and arms the round. Returns false if not affordable.
  bool start() {
    if (isActive) return false;
    config = DifficultyConfig.of(game.difficulty);
    betAmount = game.bet;
    if (!game.spendCoins(betAmount)) return false;
    step = 0;
    currentMultiplier = 1.0;
    lastWin = 0;
    // New provably-fair draw for this round.
    _serverSeed = _randomHex(32);
    _nonce++;
    crashPoint = _computeCrashPoint();
    status = RoundStatus.waiting;
    notifyListeners();
    return true;
  }

  double _computeCrashPoint() {
    final message = utf8.encode('$_clientSeed:$_nonce');
    final hmac = Hmac(sha256, utf8.encode(_serverSeed));
    final digest = hmac.convert(message).toString();
    return crashPointFromHash(digest, houseEdge: DifficultyConfig.houseEdge);
  }

  /// Decides the outcome of the next lane and switches to the jumping state.
  /// The rooster survives only if the target lane's multiplier is still within
  /// the crash point.
  bool beginJump() {
    if (status != RoundStatus.waiting) return false;
    final target = config.multiplierForStep(step + 1);
    _pendingSurvive = target <= crashPoint;
    status = RoundStatus.jumping;
    notifyListeners();
    return _pendingSurvive;
  }

  /// Applies the decided outcome once the jump animation lands.
  void resolveJump() {
    if (status != RoundStatus.jumping) return;
    if (_pendingSurvive) {
      step++;
      currentMultiplier = config.multiplierForStep(step);
      if (reachedEnd) {
        _payout();
      } else {
        status = RoundStatus.waiting;
      }
    } else {
      status = RoundStatus.crashed;
    }
    notifyListeners();
  }

  void cashOut() {
    if (!canCashOut) return;
    _payout();
  }

  void _payout() {
    lastWin = currentWin.round();
    game.addCoins(lastWin);
    game.recordWin(lastWin);
    status = RoundStatus.cashedOut;
    notifyListeners();
  }

  void reset() {
    status = RoundStatus.idle;
    step = 0;
    currentMultiplier = 1.0;
    betAmount = 0;
    notifyListeners();
  }

  String _randomHex(int bytes) {
    final b = List<int>.generate(bytes, (_) => _rng.nextInt(256));
    return b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  }
}
