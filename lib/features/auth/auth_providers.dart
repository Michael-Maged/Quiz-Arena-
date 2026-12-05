import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_auth_repository.dart';
import '../../core/fakes/fake_voice_service.dart';
import '../../core/theme/theme_view_model.dart';
import 'data_sources/players_store.dart';
import 'data_sources/players_tables.dart';

/// Part 1's providers. Swap a fake for the real version here, in one line.
/// Register Part 1's tables (players) on `deps.database` here too.
List<SingleChildWidget> authProviders(AppDependencies deps) {
  // First in buildProviders: other parts' tables may point to players.
  deps.database.registerTables(playersTables);

  return [
    // Reads the saved choice at once, so the first frame has the right theme.
    ChangeNotifierProvider<ThemeViewModel>(
      create: (_) => ThemeViewModel(preferences: deps.preferences),
    ),
    Provider<PlayersStore>.value(value: PlayersStore(deps.database)),
    Provider<AuthRepository>.value(value: FakeAuthRepository()),
    Provider<VoiceService>.value(value: FakeVoiceService()),
  ];
}
