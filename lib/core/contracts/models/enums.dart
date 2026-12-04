/// Question difficulty, as used by the Open Trivia Database.
enum Difficulty {
  easy,
  medium,
  hard;

  /// Parses `"easy"`, `"medium"` or `"hard"`. Returns `null` for anything else.
  static Difficulty? tryParse(String? value) {
    for (final d in Difficulty.values) {
      if (d.name == value) return d;
    }
    return null;
  }
}

/// The ways a match can be played.
enum GameMode {
  solo,
  passAndPlay,
  challenge,
  pack,
  daily;

  /// Parses a stored [GameMode.name]. Falls back to [GameMode.solo].
  static GameMode parse(String value) => GameMode.values.firstWhere(
        (m) => m.name == value,
        orElse: () => GameMode.solo,
      );

  /// Whether a match in this mode is uploaded to the online leaderboards.
  /// Pass-and-play players are not signed-in accounts, so their scores stay local.
  bool get countsForLeaderboard =>
      this == GameMode.solo || this == GameMode.daily;
}
