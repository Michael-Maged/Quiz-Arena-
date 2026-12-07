import '../../app/routes.dart';

/// One voice command: the phrases that trigger it and the screen it opens.
class VoiceCommand {
  const VoiceCommand({required this.name, required this.phrases, required this.route});

  /// Shown to the player, for example "Opening leaderboard".
  final String name;

  /// Lowercase words or word groups. Any of them anywhere in what was said triggers
  /// the command, so "open the leaderboard please" matches "leaderboard".
  final List<String> phrases;

  final String route;
}

/// The voice commands available from the mic button on the main screens, and the
/// matcher that turns what the player said into one of them. Owner: Part 1.
abstract final class VoiceCommands {
  static final all = [
    VoiceCommand(
      name: 'Solo game',
      phrases: ['solo', 'single player', 'play alone'],
      route: '${Routes.setup}?mode=solo',
    ),
    VoiceCommand(
      name: 'Pass and play',
      phrases: ['pass and play', 'pass & play', 'pass play', 'multiplayer'],
      route: '${Routes.setup}?mode=pass',
    ),
    VoiceCommand(
      name: 'Challenge a friend',
      phrases: ['challenge a friend', 'challenge my friend', 'new challenge'],
      route: Routes.challengeNew,
    ),
    VoiceCommand(
      name: 'Challenges',
      phrases: ['challenges', 'my challenges'],
      route: Routes.arenaTab(ArenaTab.challenges),
    ),
    VoiceCommand(
      name: 'Leaderboard',
      phrases: ['leaderboard', 'leader board', 'ranking', 'rankings'],
      route: Routes.arenaTab(ArenaTab.leaderboard),
    ),
    VoiceCommand(
      name: 'History',
      phrases: ['history', 'stats', 'statistics', 'my matches'],
      route: Routes.arenaTab(ArenaTab.history),
    ),
    VoiceCommand(
      name: 'Profile',
      phrases: ['profile', 'settings', 'my account'],
      route: Routes.arenaTab(ArenaTab.profile),
    ),
    VoiceCommand(
      name: 'Question packs',
      phrases: ['pack', 'packs', 'question pack', 'custom pack'],
      route: Routes.packs,
    ),
    // The daily challenge card is on Home.
    VoiceCommand(
      name: 'Daily challenge',
      phrases: ['daily', 'daily challenge', 'today s challenge'],
      route: Routes.home,
    ),
    VoiceCommand(
      name: 'Home',
      phrases: ['home', 'go home', 'main menu', 'go back home'],
      route: Routes.home,
    ),
  ];

  /// An example to show when nothing matched.
  static const hint = 'Try "open leaderboard" or "start solo game"';

  /// The command in [spoken], or `null` when none matches.
  ///
  /// When several match, the **longest** phrase wins, so "challenge a friend"
  /// beats "challenges" and "daily challenge" beats "challenge".
  static VoiceCommand? match(String spoken) {
    final words = ' ${_normalize(spoken)} ';
    VoiceCommand? best;
    var bestLength = 0;
    for (final command in all) {
      for (final phrase in command.phrases) {
        final normalized = _normalize(phrase);
        // Surrounded by spaces: whole words only, so "home" doesn't match "homework".
        if (normalized.length > bestLength && words.contains(' $normalized ')) {
          best = command;
          bestLength = normalized.length;
        }
      }
    }
    return best;
  }

  /// Lowercase, punctuation turned into spaces, single spaces.
  static String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9& ]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
