import 'package:provider/single_child_widget.dart';

import '../features/auth/auth_providers.dart';
import '../features/game/game_providers.dart';
import '../features/home/home_providers.dart';
import '../features/packs/packs_providers.dart';
import '../features/setup/setup_providers.dart';
import '../features/sync/sync_providers.dart';
import 'app_dependencies.dart';

/// Collects every part's providers.
///
/// The order matters: each part registers its tables while building its providers,
/// and tables with foreign keys must come after the tables they point to
/// (players → categories → cached_questions → matches → packs → pending tables).
List<SingleChildWidget> buildProviders(AppDependencies deps) => [
      ...authProviders(deps), // Part 1
      ...setupProviders(deps), // Part 2
      ...gameProviders(deps), // Part 3
      ...packsProviders(deps), // Part 5
      ...syncProviders(deps), // Part 4
      // Last: Home reads providers from Parts 2, 4 and 5.
      ...homeProviders(deps), // Part 1
    ];
