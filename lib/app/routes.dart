/// Every route name in the app, agreed in the shared setup.
///
/// Use these constants instead of typing paths: `context.go(Routes.home)`.
abstract final class Routes {
  // Part 1
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const home = '/home';

  // Part 2 – query: ?mode=solo|pass
  static const setup = '/setup';

  // Part 3 – `extra`: GameConfig / the match ID
  static const game = '/game';
  static const results = '/results';

  // Part 4 (shell) – query: ?tab=leaderboard|history|challenges|profile
  static const arena = '/arena';

  // Part 5
  static const packs = '/packs';
  static const packEdit = '/packs/edit'; // + /:id
  static const challengeNew = '/challenge/new';
  static const challenge = '/challenge'; // + /:id

  /// `/arena?tab=...`
  static String arenaTab(ArenaTab tab) => '$arena?tab=${tab.name}';
}

/// The tabs of the Arena screen (screen 6).
enum ArenaTab {
  leaderboard,
  history,
  challenges,
  profile;

  static ArenaTab parse(String? value) => ArenaTab.values.firstWhere(
        (t) => t.name == value,
        orElse: () => ArenaTab.leaderboard,
      );
}
