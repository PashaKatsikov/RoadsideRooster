class LeaderboardEntry {
  final String name;

  /// Coins earned — the value the board is ranked by.
  final int score;

  /// Player level, shown next to the name.
  final int level;
  final bool isPlayer;

  const LeaderboardEntry({
    required this.name,
    required this.score,
    this.level = 1,
    this.isPlayer = false,
  });

  Map<String, dynamic> toJson() =>
      {'name': name, 'score': score, 'level': level};

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) =>
      LeaderboardEntry(
        name: json['name'] as String,
        score: json['score'] as int,
        level: json['level'] as int? ?? 1,
      );
}
