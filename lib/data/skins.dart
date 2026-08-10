import 'package:flutter/material.dart';

/// Cosmetic rooster skins. The game ships one rooster pose set, so a skin is a
/// colour wash applied over the sprites (plus a special "golden" treatment).
class Skin {
  final String id;
  final String name;
  final int coinPrice;
  final int tokenPrice;
  final Color tint;

  /// 0 = no tint, 1 = full tint.
  final double tintStrength;
  final bool golden;

  const Skin({
    required this.id,
    required this.name,
    this.coinPrice = 0,
    this.tokenPrice = 0,
    this.tint = Colors.transparent,
    this.tintStrength = 0,
    this.golden = false,
  });

  bool get isFree => coinPrice == 0 && tokenPrice == 0;
  bool get isPremium => tokenPrice > 0;
}

class Skins {
  Skins._();

  static const Skin classic = Skin(id: 'classic', name: 'Farmyard');

  static const List<Skin> all = [
    classic,
    Skin(
      id: 'frost',
      name: 'Frostbeak',
      coinPrice: 3000,
      tint: Color(0xFFB8E8FF),
      tintStrength: 0.35,
    ),
    Skin(
      id: 'ember',
      name: 'Ember',
      coinPrice: 6000,
      tint: Color(0xFFFF7A3C),
      tintStrength: 0.45,
    ),
    Skin(
      id: 'lime',
      name: 'Lime Punk',
      coinPrice: 12000,
      tint: Color(0xFF8CFF5A),
      tintStrength: 0.5,
    ),
    Skin(
      id: 'plum',
      name: 'Royal Plum',
      coinPrice: 20000,
      tint: Color(0xFFB46CFF),
      tintStrength: 0.5,
    ),
    Skin(
      id: 'midnight',
      name: 'Midnight',
      tokenPrice: 25,
      tint: Color(0xFF343A46),
      tintStrength: 0.6,
    ),
    Skin(
      id: 'golden',
      name: 'Golden Crest',
      tokenPrice: 60,
      tint: Color(0xFFFFD24A),
      tintStrength: 0.55,
      golden: true,
    ),
  ];

  static Skin byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => classic);
}
