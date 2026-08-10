import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

import 'game_state.dart';
import 'leaderboard.dart';

/// Local persistence backed by shared_preferences (JSON encoded).
class StorageRepository {
  StorageRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _stateKey = 'rr_game_state';
  static const _leaderboardKey = 'rr_leaderboard';

  static Future<StorageRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageRepository(prefs);
  }

  GameState loadState() {
    final raw = _prefs.getString(_stateKey);
    if (raw == null) return GameState();
    try {
      return GameState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return GameState();
    }
  }

  Future<void> saveState(GameState state) async {
    await _prefs.setString(_stateKey, jsonEncode(state.toJson()));
  }

  List<LeaderboardEntry> loadLeaderboard() {
    final raw = _prefs.getString(_leaderboardKey);
    if (raw == null) {
      final seeded = _seedLeaderboard();
      _prefs.setString(
        _leaderboardKey,
        jsonEncode(seeded.map((e) => e.toJson()).toList()),
      );
      return seeded;
    }
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _seedLeaderboard();
    }
  }

  Future<void> saveLeaderboard(List<LeaderboardEntry> entries) async {
    await _prefs.setString(
      _leaderboardKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  static const _botNames = [
    'CrestRunner',
    'KerbHopper',
    'SunriseSam',
    'GravelGus',
    'TailfeatherTom',
    'CurbsideKing',
    'DawnCaller',
    'BantamBlitz',
    'HayloftHero',
    'LaneLegend',
    'SpurAndStrut',
    'MorningRoar',
    'PebbleDodger',
    'BarnyardBaron',
    'AsphaltPlume',
  ];

  List<LeaderboardEntry> _seedLeaderboard() {
    final rng = math.Random();
    final entries = _botNames.map((n) {
      final score = 5000 + rng.nextInt(120000);
      // Roughly tie level to coins earned, with a little variance.
      final level = (score / 6000).floor() + 1 + rng.nextInt(4);
      return LeaderboardEntry(name: n, score: score, level: level);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return entries;
  }
}
