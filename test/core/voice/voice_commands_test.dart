import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/voice/voice_commands.dart';

String? _route(String spoken) => VoiceCommands.match(spoken)?.route;

void main() {
  test('"open the leaderboard please" opens the leaderboard tab', () {
    expect(_route('open the leaderboard please'), '/arena?tab=leaderboard');
  });

  test('each command from the plan opens its screen', () {
    expect(_route('start solo game'), '${Routes.setup}?mode=solo');
    expect(_route('pass and play'), '${Routes.setup}?mode=pass');
    expect(_route('open leaderboard'), Routes.arenaTab(ArenaTab.leaderboard));
    expect(_route('my profile'), Routes.arenaTab(ArenaTab.profile));
    expect(_route('daily challenge'), Routes.home);
    expect(_route('go home'), Routes.home);
  });

  test('case and punctuation do not matter', () {
    expect(_route('Open LEADERBOARD!'), Routes.arenaTab(ArenaTab.leaderboard));
    expect(_route('Pass-and-play, please.'), '${Routes.setup}?mode=pass');
  });

  test('the longest matching phrase wins', () {
    expect(_route('challenge a friend'), Routes.challengeNew);
    expect(_route('show my challenges'), Routes.arenaTab(ArenaTab.challenges));
  });

  test('only whole words match', () {
    expect(_route('homework'), isNull);
    expect(_route('impossible'), isNull);
  });

  test('anything else is not understood', () {
    expect(VoiceCommands.match('um I do not know'), isNull);
    expect(VoiceCommands.match(''), isNull);
  });

  test('other screens are reachable too', () {
    expect(_route('show my stats'), Routes.arenaTab(ArenaTab.history));
    expect(_route('open settings'), Routes.arenaTab(ArenaTab.profile));
    expect(_route('question packs'), Routes.packs);
  });
}
