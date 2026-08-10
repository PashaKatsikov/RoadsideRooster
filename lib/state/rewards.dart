// Reward definitions for the daily bonus and the fortune wheel.

class DailyReward {
  final int day;
  final int coins;
  final int tokens;
  final bool superChest;

  const DailyReward({
    required this.day,
    required this.coins,
    this.tokens = 0,
    this.superChest = false,
  });

  String get label => superChest ? 'Super Crate' : '$coins';
}

const List<DailyReward> kDailyRewards = [
  DailyReward(day: 1, coins: 1000),
  DailyReward(day: 2, coins: 1500),
  DailyReward(day: 3, coins: 2000),
  DailyReward(day: 4, coins: 2500),
  DailyReward(day: 5, coins: 3000),
  DailyReward(day: 6, coins: 4000),
  DailyReward(day: 7, coins: 10000, tokens: 25, superChest: true),
];

enum WheelRewardType { coins, tokens, mega }

class WheelSegment {
  final String label;
  final WheelRewardType type;
  final int amount;
  final double weight;

  const WheelSegment({
    required this.label,
    required this.type,
    required this.amount,
    required this.weight,
  });
}

const List<WheelSegment> kWheelSegments = [
  WheelSegment(
      label: '500', type: WheelRewardType.coins, amount: 500, weight: 28),
  WheelSegment(
      label: '1000', type: WheelRewardType.coins, amount: 1000, weight: 20),
  WheelSegment(
      label: '5 Tokens', type: WheelRewardType.tokens, amount: 5, weight: 16),
  WheelSegment(
      label: '2000', type: WheelRewardType.coins, amount: 2000, weight: 14),
  WheelSegment(
      label: '10 Tokens', type: WheelRewardType.tokens, amount: 10, weight: 10),
  WheelSegment(
      label: 'MEGA', type: WheelRewardType.mega, amount: 15000, weight: 6),
  WheelSegment(
      label: '750', type: WheelRewardType.coins, amount: 750, weight: 6),
];
