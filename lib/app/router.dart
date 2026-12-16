import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/contracts/contracts.dart';
import '../features/arena/views/arena_screen.dart';
import '../features/auth/views/forgot_password_screen.dart';
import '../features/auth/views/login_screen.dart';
import '../features/auth/views/register_screen.dart';
import '../features/auth/views/splash_screen.dart';
import '../features/challenges/views/challenge_detail_screen.dart';
import '../features/challenges/views/new_challenge_screen.dart';
import '../features/game/game_providers.dart';
import '../features/game/models/game_outcome.dart';
import '../features/home/views/home_screen.dart';
import '../features/packs/repositories/question_pack_repository.dart';
import '../features/packs/view_models/pack_editor_view_model.dart';
import '../features/packs/views/pack_editor_screen.dart';
import '../features/packs/views/question_packs_screen.dart';
import '../features/results/views/results_screen.dart';
import '../features/setup/views/setup_screen.dart';
import 'routes.dart';

/// All routes of the app. Each part swaps its placeholder for its real screen here
/// (through a pull request, because this file is shared).
GoRouter buildRouter({String initialLocation = Routes.splash}) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        // Part 1
        GoRoute(
          path: Routes.splash,
          builder: (_, _) => const SplashScreen(),
        ),
        GoRoute(
          path: Routes.login,
          builder: (_, _) => const LoginScreen(),
        ),
        GoRoute(
          path: Routes.register,
          builder: (_, _) => const RegisterScreen(),
        ),
        GoRoute(
          path: Routes.forgotPassword,
          builder: (_, _) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: Routes.home,
          builder: (_, _) => const HomeScreen(),
        ),
        // Part 2
        GoRoute(
          path: Routes.setup,
          builder: (_, state) => SetupScreen(
            mode: SetupScreen.modeFromQuery(state.uri.queryParameters['mode']),
          ),
        ),
        // Part 3
        GoRoute(
          path: Routes.game,
          builder: (_, state) {
            final extra = state.extra;
            return GamePage(config: extra is GameConfig ? extra : null);
          },
        ),
        GoRoute(
          path: Routes.results,
          builder: (_, state) {
            final extra = state.extra;
            return ResultsPage(
              outcome: extra is GameOutcome ? extra : null,
              matchId: extra is String ? extra : null,
            );
          },
        ),
        // Part 4
        GoRoute(
          path: Routes.arena,
          builder: (_, state) =>
              ArenaScreen(initialTab: ArenaTab.parse(state.uri.queryParameters['tab'])),
        ),
        // Part 5
        GoRoute(
          path: Routes.packs,
          builder: (_, _) => const QuestionPacksScreen(),
          routes: [
            GoRoute(
              path: 'edit/:id',
              builder: (context, state) {
                final packId = state.pathParameters['id']!;
                return ChangeNotifierProvider<PackEditorViewModel>(
                  key: ValueKey(packId),
                  create: (context) => PackEditorViewModel(
                    context.read<QuestionPackRepository>(),
                    packId: packId,
                  ),
                  child: PackEditorScreen(packId: packId),
                );
              },
            ),
          ],
        ),
        GoRoute(
          path: Routes.challengeNew,
          builder: (_, _) => const NewChallengeScreen(),
        ),
        GoRoute(
          path: '${Routes.challenge}/:id',
          builder: (_, state) {
            final extra = state.extra;
            return ChallengeDetailScreen(
              challengeId: state.pathParameters['id']!,
              preview: extra is ChallengePreview ? extra : null,
            );
          },
        ),
      ],
    );
