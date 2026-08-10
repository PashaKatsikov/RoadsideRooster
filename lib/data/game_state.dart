import 'difficulty.dart';

/// Persistent player state.
class GameState {
  int coins;
  int tokens;
  int totalXp;
  int dailyStreak;
  String? lastDailyClaim; // yyyy-mm-dd
  int lastWheelSpinMs; // epoch ms, 0 = never
  List<String> ownedSkins;
  String activeSkin;
  String activeRoom;
  int bestWin;
  Difficulty difficulty;
  int bet;
  bool onboarded;
  bool soundEnabled;
  bool musicEnabled;
  bool vibrationEnabled;

  GameState({
    this.coins = 1000,
    this.tokens = 0,
    this.totalXp = 0,
    this.dailyStreak = 0,
    this.lastDailyClaim,
    this.lastWheelSpinMs = 0,
    List<String>? ownedSkins,
    this.activeSkin = 'classic',
    this.activeRoom = 'classic',
    this.bestWin = 0,
    this.difficulty = Difficulty.medium,
    this.bet = 200,
    this.onboarded = false,
    this.soundEnabled = true,
    this.musicEnabled = true,
    this.vibrationEnabled = true,
  }) : ownedSkins = ownedSkins ?? ['classic'];

  /// XP required to advance from [level] to the next level.
  static int xpForLevel(int level) => level * 120;

  /// Current level derived from [totalXp] (1-based).
  int get level {
    int lvl = 1;
    int remaining = totalXp;
    while (remaining >= xpForLevel(lvl)) {
      remaining -= xpForLevel(lvl);
      lvl++;
    }
    return lvl;
  }

  /// XP accumulated within the current level.
  int get xpIntoLevel {
    int lvl = 1;
    int remaining = totalXp;
    while (remaining >= xpForLevel(lvl)) {
      remaining -= xpForLevel(lvl);
      lvl++;
    }
    return remaining;
  }

  int get xpToNextLevel => xpForLevel(level);

  double get levelProgress =>
      xpToNextLevel == 0 ? 0 : xpIntoLevel / xpToNextLevel;

  Map<String, dynamic> toJson() => {
        'coins': coins,
        'tokens': tokens,
        'totalXp': totalXp,
        'dailyStreak': dailyStreak,
        'lastDailyClaim': lastDailyClaim,
        'lastWheelSpinMs': lastWheelSpinMs,
        'ownedSkins': ownedSkins,
        'activeSkin': activeSkin,
        'activeRoom': activeRoom,
        'bestWin': bestWin,
        'difficulty': difficulty.index,
        'bet': bet,
        'onboarded': onboarded,
        'soundEnabled': soundEnabled,
        'musicEnabled': musicEnabled,
        'vibrationEnabled': vibrationEnabled,
      };

  factory GameState.fromJson(Map<String, dynamic> json) => GameState(
        coins: json['coins'] as int? ?? 1000,
        tokens: json['tokens'] as int? ?? 0,
        totalXp: json['totalXp'] as int? ?? 0,
        dailyStreak: json['dailyStreak'] as int? ?? 0,
        lastDailyClaim: json['lastDailyClaim'] as String?,
        lastWheelSpinMs: json['lastWheelSpinMs'] as int? ?? 0,
        ownedSkins:
            (json['ownedSkins'] as List?)?.map((e) => e as String).toList() ??
                ['classic'],
        activeSkin: json['activeSkin'] as String? ?? 'classic',
        activeRoom: json['activeRoom'] as String? ?? 'classic',
        bestWin: json['bestWin'] as int? ?? 0,
        difficulty:
            Difficulty.values[(json['difficulty'] as int? ?? 1).clamp(0, 3)],
        bet: json['bet'] as int? ?? 200,
        onboarded: json['onboarded'] as bool? ?? false,
        soundEnabled: json['soundEnabled'] as bool? ?? true,
        musicEnabled: json['musicEnabled'] as bool? ?? true,
        vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
      );
}
