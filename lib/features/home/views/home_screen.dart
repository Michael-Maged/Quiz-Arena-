import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/voice/voice_command_button.dart';
import '../view_models/home_view_model.dart';
import 'home_cards.dart';

/// Screen 2, Home: greeting, day streak, daily challenge and the four game modes.
/// Owner: Part 1.
///
/// - Phone (narrow): everything in one column, the modes as a list.
/// - Tablet / landscape ([wideBreakpoint] or wider): streak and daily challenge side
///   by side, and the modes as a 2-column grid.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const wideBreakpoint = 600.0;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GoRouter? _router;
  String? _lastPath = Routes.home;

  @override
  void initState() {
    super.initState();
    // After the first frame: loading notifies listeners, which can't happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeViewModel>().load();
    });
  }

  // Home opens the other screens with push, so it stays alive under them and
  // initState doesn't run again when the player comes back (with pop or with
  // go(Routes.home)). Reload the streak each time the route returns to Home,
  // so a match finished meanwhile counts right away.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router;
      router?.routerDelegate.addListener(_onRouteChanged);
    }
  }

  void _onRouteChanged() {
    final router = _router;
    if (router == null || !mounted) return;
    // The top match: with push the configuration's own uri stays /home.
    final config = router.routerDelegate.currentConfiguration;
    if (config.isEmpty) return;
    final path = Uri.parse(config.last.matchedLocation).path;
    if (path == Routes.home && _lastPath != Routes.home) {
      context.read<HomeViewModel>().load();
    }
    _lastPath = path;
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _explainLocked(String what) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Create an account to $what'),
          action: SnackBarAction(
            label: 'Create account',
            onPressed: () => context.push(Routes.register),
          ),
        ),
      );
  }

  void _openMode(HomeViewModel vm, HomeMode mode) {
    if (!vm.canPlay(mode)) return _explainLocked('challenge friends');
    context.push(mode.route);
  }

  void _openLeaderboard(HomeViewModel vm) {
    if (!vm.canOpenLeaderboard) return _explainLocked('join the leaderboards');
    context.push(Routes.arenaTab(ArenaTab.leaderboard));
  }

  Future<void> _playDaily(HomeViewModel vm) async {
    final config = await vm.startDailyChallenge();
    if (config != null && mounted) context.push(Routes.game, extra: config);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;

    final streak = StreakCard(streak: vm.streak);
    final daily = DailyChallengeCard(
      played: vm.dailyPlayed,
      loading: vm.dailyLoading,
      error: vm.dailyError,
      onPlay: () => _playDaily(vm),
    );
    final modes = [
      for (final mode in HomeMode.values)
        ModeCard(mode: mode, locked: !vm.canPlay(mode), onTap: () => _openMode(vm, mode)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Arena'),
        actions: [
          const VoiceCommandButton(),
          IconButton(
            tooltip: 'Leaderboards',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => _openLeaderboard(vm),
          ),
          IconButton(
            tooltip: 'Profile & settings',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push(Routes.arenaTab(ArenaTab.profile)),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: vm.load,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= HomeScreen.wideBreakpoint;
              return ListView(
                padding: EdgeInsets.all(spacing.md),
                children: [
                  Text('Hi, ${vm.player?.nickname ?? 'player'}!', style: text.headlineSmall),
                  SizedBox(height: spacing.md),
                  if (vm.isGuest) ...[
                    GuestBanner(onCreateAccount: () => context.push(Routes.register)),
                    SizedBox(height: spacing.md),
                  ],
                  if (wide)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: streak),
                          SizedBox(width: spacing.md),
                          Expanded(child: daily),
                        ],
                      ),
                    )
                  else ...[
                    streak,
                    SizedBox(height: spacing.md),
                    daily,
                  ],
                  SizedBox(height: spacing.lg),
                  Text('Game modes', style: text.titleMedium),
                  SizedBox(height: spacing.sm),
                  if (wide)
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: spacing.sm,
                      crossAxisSpacing: spacing.sm,
                      childAspectRatio: 3.2,
                      children: modes,
                    )
                  else
                    for (final card in modes)
                      Padding(padding: EdgeInsets.only(bottom: spacing.sm), child: card),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
