import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_trivia_repository.dart';

/// Part 2's providers. Swap a fake for the real version here, in one line.
/// Register Part 2's tables (categories, cached_questions) on `deps.database` here too.
List<SingleChildWidget> setupProviders(AppDependencies deps) => [
      Provider<TriviaRepository>.value(value: FakeTriviaRepository()),
    ];
