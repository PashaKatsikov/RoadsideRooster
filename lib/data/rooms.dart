import 'package:flutter/material.dart';
import '../core/app_assets.dart';

/// Street themes unlocked as the player levels up.
class GameRoom {
  final String id;
  final String name;
  final int unlockLevel;
  final String background;

  /// Tint blended over the road area to differentiate themes.
  final Color roadTint;

  const GameRoom({
    required this.id,
    required this.name,
    required this.unlockLevel,
    required this.background,
    this.roadTint = Colors.transparent,
  });
}

class Rooms {
  Rooms._();

  static const List<GameRoom> all = [
    GameRoom(
      id: 'classic',
      name: 'Country Lane',
      unlockLevel: 1,
      background: AppAssets.bgStart,
    ),
    GameRoom(
      id: 'downtown',
      name: 'Downtown Dash',
      unlockLevel: 5,
      background: AppAssets.bgFull,
      roadTint: Color(0x332E6BFF),
    ),
    GameRoom(
      id: 'nightshift',
      name: 'Night Shift',
      unlockLevel: 10,
      background: AppAssets.bgFull,
      roadTint: Color(0x33B400FF),
    ),
    GameRoom(
      id: 'jackpot',
      name: 'Jackpot Boulevard',
      unlockLevel: 20,
      background: AppAssets.bgEnd,
      roadTint: Color(0x33FF9500),
    ),
  ];

  static GameRoom byId(String id) =>
      all.firstWhere((r) => r.id == id, orElse: () => all.first);

  static List<GameRoom> unlockedFor(int level) =>
      all.where((r) => level >= r.unlockLevel).toList();
}
