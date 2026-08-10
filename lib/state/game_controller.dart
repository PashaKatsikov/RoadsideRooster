import 'dart:math' as math;
import 'package:flutter/foundation.dart';

import '../data/difficulty.dart';
import '../data/game_state.dart';
import '../data/leaderboard.dart';
import '../data/rooms.dart';
import '../data/skins.dart';
import '../data/storage_repository.dart';
import 'rewards.dart';

class LevelUpResult {
  final int newLevel;
  final int coinReward;
  final int tokenReward;
  final GameRoom? unlockedRoom;
  const LevelUpResult(
      this.newLevel, this.coinReward, this.tokenReward, this.unlockedRoom);
}

class WheelResult {
  final WheelSegment segment;
  final int index;
  const WheelResult(this.segment, this.index);
}

/// Holds the persistent player state and all meta-progression logic.
class GameController extends ChangeNotifier {
  GameController(this._repo) : _state = _repo.loadState() {
    _leaderboard = _repo.loadLeaderboard();
  }

  final StorageRepository _repo;
  final GameState _state;
  late List<LeaderboardEntry> _leaderboard;
  final math.Random _rng = math.Random();

  GameState get state => _state;
  int get coins => _state.coins;
  int get tokens => _state.tokens;
  int get level => _state.level;
  double get levelProgress => _state.levelProgress;
  int get bet => _state.bet;
  Difficulty get difficulty => _state.difficulty;
  String get activeSkin => _state.activeSkin;
  String get activeRoom => _state.activeRoom;
  List<String> get ownedSkins => _state.ownedSkins;
  int get bestWin => _state.bestWin;
  bool get onboarded => _state.onboarded;
  bool get soundEnabled => _state.soundEnabled;
  bool get musicEnabled => _state.musicEnabled;
  bool get vibrationEnabled => _state.vibrationEnabled;

  static const int minBet = 50;

  void _persist() {
    _repo.saveState(_state);
    notifyListeners();
  }

  void setSoundEnabled(bool enabled) {
    _state.soundEnabled = enabled;
    _persist();
  }

  void setMusicEnabled(bool enabled) {
    _state.musicEnabled = enabled;
    _persist();
  }

  void setVibrationEnabled(bool enabled) {
    _state.vibrationEnabled = enabled;
    _persist();
  }

  // --- Currency ---------------------------------------------------------
  void addCoins(int amount) {
    _state.coins += amount;
    _persist();
  }

  bool spendCoins(int amount) {
    if (_state.coins < amount) return false;
    _state.coins -= amount;
    _persist();
    return true;
  }

  void addTokens(int amount) {
    _state.tokens += amount;
    _persist();
  }

  // --- Bet / difficulty -------------------------------------------------
  void setBet(int value) {
    final maxBet = math.max(minBet, _state.coins);
    _state.bet = value.clamp(minBet, maxBet);
    _persist();
  }

  void changeBet(int delta) => setBet(_state.bet + delta);

  void setMaxBet() => setBet(_state.coins);

  void setDifficulty(Difficulty d) {
    _state.difficulty = d;
    _persist();
  }

  // --- XP / levels ------------------------------------------------------
  /// Adds XP and returns level-up info if a level was gained.
  LevelUpResult? addXp(int amount) {
    final before = _state.level;
    _state.totalXp += amount;
    final after = _state.level;
    if (after > before) {
      // Coin reward grows with level.
      final coinReward = 300 + after * 250;
      // Tokens are granted at jubilee levels (bigger ones give more).
      final tokenReward = _tokenRewardForLevel(after);
      _state.coins += coinReward;
      _state.tokens += tokenReward;
      GameRoom? unlocked;
      for (final room in Rooms.all) {
        if (room.unlockLevel > before && room.unlockLevel <= after) {
          unlocked = room;
        }
      }
      _persist();
      return LevelUpResult(after, coinReward, tokenReward, unlocked);
    }
    _persist();
    return null;
  }

  /// Tokens awarded when reaching [level] (only on jubilee milestones).
  int _tokenRewardForLevel(int level) {
    if (level % 25 == 0) return 25 + level; // grand jubilee
    if (level % 10 == 0) return 10 + level ~/ 2;
    if (level % 5 == 0) return 3 + level ~/ 5;
    return 0;
  }

  // --- Rooms ------------------------------------------------------------
  bool isRoomUnlocked(GameRoom room) => level >= room.unlockLevel;

  void selectRoom(String id) {
    final room = Rooms.byId(id);
    if (!isRoomUnlocked(room)) return;
    _state.activeRoom = id;
    _persist();
  }

  GameRoom get currentRoom => Rooms.byId(_state.activeRoom);

  // --- Skins ------------------------------------------------------------
  bool ownsSkin(String id) => _state.ownedSkins.contains(id);

  bool buySkin(Skin skin) {
    if (ownsSkin(skin.id)) return true;
    if (skin.tokenPrice > 0) {
      if (_state.tokens < skin.tokenPrice) return false;
      _state.tokens -= skin.tokenPrice;
    } else {
      if (_state.coins < skin.coinPrice) return false;
      _state.coins -= skin.coinPrice;
    }
    _state.ownedSkins.add(skin.id);
    _persist();
    return true;
  }

  void selectSkin(String id) {
    if (!ownsSkin(id)) return;
    _state.activeSkin = id;
    _persist();
  }

  // --- Onboarding -------------------------------------------------------
  void completeOnboarding() {
    if (_state.onboarded) return;
    _state.onboarded = true;
    _persist();
  }

  // --- Daily bonus ------------------------------------------------------
  static String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static DateTime _parse(String s) {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  bool get canClaimDaily => _state.lastDailyClaim != _today();

  int get currentStreakDay => _state.dailyStreak;

  /// The reward the player would get if they claim now.
  DailyReward get pendingDailyReward {
    final nextDay = _nextDailyDay();
    return kDailyRewards[(nextDay - 1).clamp(0, kDailyRewards.length - 1)];
  }

  int _nextDailyDay() {
    if (_state.lastDailyClaim == null) return 1;
    final last = _parse(_state.lastDailyClaim!);
    final today = _parse(_today());
    final diff = today.difference(last).inDays;
    if (diff == 1) {
      // consecutive day -> advance streak (cycle of 7)
      return (_state.dailyStreak % 7) + 1;
    } else if (diff == 0) {
      return _state.dailyStreak == 0 ? 1 : _state.dailyStreak;
    }
    // missed a day -> reset
    return 1;
  }

  DailyReward? claimDaily() {
    if (!canClaimDaily) return null;
    final day = _nextDailyDay();
    final reward = kDailyRewards[(day - 1).clamp(0, kDailyRewards.length - 1)];
    var coins = reward.coins;
    var tokens = reward.tokens;
    if (reward.superChest) {
      // Geometric-ish surprise on top for streak day 7.
      coins += 2000 * (1 + _rng.nextInt(5));
    }
    _state.coins += coins;
    _state.tokens += tokens;
    _state.dailyStreak = day;
    _state.lastDailyClaim = _today();
    _persist();
    return DailyReward(
      day: day,
      coins: coins,
      tokens: tokens,
      superChest: reward.superChest,
    );
  }

  // --- Fortune wheel ----------------------------------------------------
  static const int wheelCooldownMs = 4 * 60 * 60 * 1000;

  Duration get wheelCooldownRemaining {
    if (_state.lastWheelSpinMs == 0) return Duration.zero;
    final elapsed =
        DateTime.now().millisecondsSinceEpoch - _state.lastWheelSpinMs;
    final remaining = wheelCooldownMs - elapsed;
    return remaining <= 0 ? Duration.zero : Duration(milliseconds: remaining);
  }

  bool get canSpinWheel => wheelCooldownRemaining == Duration.zero;

  /// Decides the wheel outcome (weighted) without yet granting the reward.
  WheelResult rollWheel() {
    final total = kWheelSegments.fold<double>(0, (s, e) => s + e.weight);
    var r = _rng.nextDouble() * total;
    for (var i = 0; i < kWheelSegments.length; i++) {
      r -= kWheelSegments[i].weight;
      if (r <= 0) return WheelResult(kWheelSegments[i], i);
    }
    return WheelResult(kWheelSegments.last, kWheelSegments.length - 1);
  }

  /// Grants the reward and starts the cooldown.
  void applyWheelResult(WheelSegment seg) {
    switch (seg.type) {
      case WheelRewardType.coins:
        _state.coins += seg.amount;
        break;
      case WheelRewardType.tokens:
        _state.tokens += seg.amount;
        break;
      case WheelRewardType.mega:
        _state.coins += seg.amount;
        _state.tokens += 15;
        break;
    }
    _state.lastWheelSpinMs = DateTime.now().millisecondsSinceEpoch;
    _persist();
  }

  // --- Leaderboard ------------------------------------------------------
  List<LeaderboardEntry> get leaderboard {
    final list = List<LeaderboardEntry>.from(_leaderboard);
    list.add(LeaderboardEntry(
      name: 'You',
      score: _state.coins,
      level: _state.level,
      isPlayer: true,
    ));
    list.sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  int get playerRank {
    final list = leaderboard;
    return list.indexWhere((e) => e.isPlayer) + 1;
  }

  void recordWin(int amount) {
    if (amount > _state.bestWin) {
      _state.bestWin = amount;
      _persist();
    }
  }
}
