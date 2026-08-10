import 'dart:math' as math;

/// Crash difficulty levels.
///
/// The lane multipliers grow by a per-lane "step". A higher difficulty simply
/// means a bigger step, so each lane jumps to a much higher multiplier — which,
/// under the provably-fair crash distribution, is far riskier.
enum Difficulty { easy, medium, hard, hardcore }

class DifficultyConfig {
  final Difficulty difficulty;
  final String label;

  /// Multiplier increment added on the first lane.
  final double stepBase;

  /// How much the increment grows each subsequent lane (compounding), so the
  /// step ramps up the further you go.
  final double stepGrowth;

  final int lanes;

  const DifficultyConfig({
    required this.difficulty,
    required this.label,
    required this.stepBase,
    required this.stepGrowth,
    required this.lanes,
  });

  /// House edge baked into the crash point (3%).
  static const double houseEdge = 0.03;

  static const Map<Difficulty, DifficultyConfig> configs = {
    Difficulty.easy: DifficultyConfig(
      difficulty: Difficulty.easy,
      label: 'Easy',
      stepBase: 0.05,
      stepGrowth: 1.205,
      lanes: 30,
    ),
    Difficulty.medium: DifficultyConfig(
      difficulty: Difficulty.medium,
      label: 'Medium',
      stepBase: 0.10,
      stepGrowth: 1.245,
      lanes: 26,
    ),
    Difficulty.hard: DifficultyConfig(
      difficulty: Difficulty.hard,
      label: 'Hard',
      stepBase: 0.20,
      stepGrowth: 1.29,
      lanes: 22,
    ),
    Difficulty.hardcore: DifficultyConfig(
      difficulty: Difficulty.hardcore,
      label: 'Hardcore',
      stepBase: 0.45,
      stepGrowth: 1.35,
      lanes: 18,
    ),
  };

  static DifficultyConfig of(Difficulty d) => configs[d]!;

  /// Cash-out multiplier after successfully crossing [step] lanes (1-based),
  /// floored to 2 decimals so it matches the crash-point precision.
  double multiplierForStep(int step) {
    if (step <= 0) return 1.0;
    var m = 1.0;
    var inc = stepBase;
    for (var k = 0; k < step; k++) {
      m += inc;
      inc *= stepGrowth;
    }
    return (m * 100).floorToDouble() / 100;
  }

  /// Pre-computed multipliers for all lanes (used to render the road).
  List<double> get laneMultipliers =>
      List<double>.generate(lanes, (i) => multiplierForStep(i + 1));
}

/// Provably-fair crash point (HMAC-SHA256), see `RoundController`.
double crashPointFromHash(String hexDigest, {double houseEdge = 0.03}) {
  // First 52 bits of the digest as an integer.
  final h = int.parse(hexDigest.substring(0, 13), radix: 16);
  final maxH = math.pow(2, 52).toDouble();
  var r = h / maxH;
  if (r == 0) r = 1 / maxH;
  var crash = (1 - houseEdge) / r;
  if (crash < 1.0) crash = 1.0;
  return (crash * 100).floorToDouble() / 100; // floor to 2 decimals
}
