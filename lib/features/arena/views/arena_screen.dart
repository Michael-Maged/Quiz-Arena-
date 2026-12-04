import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../../history/views/history_tab.dart';
import '../../leaderboard/views/leaderboard_tab.dart';

/// The "Leaderboards & Profile" screen (screen 6). Owner: Part 4.
///
/// Four tabs: Leaderboard, History & Stats (Part 4), Challenges (Part 5) and
/// Profile (Part 1). The first tab comes from the route (`/arena?tab=history`), so
/// notifications and voice commands can open a specific tab.
///
/// - Phone (narrow): `TabBar` at the top; swipe between tabs.
/// - Tablet / landscape (600 dp or wider): `NavigationRail` on the side.
///
/// The selected tab lives in this screen's state, so it survives rotation and the
/// switch between the two layouts.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key, this.initialTab = ArenaTab.leaderboard});

  final ArenaTab initialTab;

  /// From this width on, the tablet layout is used.
  static const railBreakpoint = 600.0;

  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaDestination {
  const _ArenaDestination(this.tab, this.label, this.icon, this.selectedIcon);

  final ArenaTab tab;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _ArenaDestination(ArenaTab.leaderboard, 'Leaderboard', Icons.emoji_events_outlined, Icons.emoji_events),
  _ArenaDestination(ArenaTab.history, 'History & Stats', Icons.insights_outlined, Icons.insights),
  _ArenaDestination(ArenaTab.challenges, 'Challenges', Icons.sports_kabaddi_outlined, Icons.sports_kabaddi),
  _ArenaDestination(ArenaTab.profile, 'Profile', Icons.person_outline, Icons.person),
];

class _ArenaScreenState extends State<ArenaScreen> with SingleTickerProviderStateMixin {
  late final TabController _controller = TabController(
    length: _destinations.length,
    initialIndex: widget.initialTab.index,
    vsync: this,
  )..addListener(_onTabChanged);

  @override
  void didUpdateWidget(ArenaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Opened again with another ?tab= (e.g. from a notification) → go to it.
    if (widget.initialTab != oldWidget.initialTab) {
      _controller.animateTo(widget.initialTab.index);
    }
  }

  void _onTabChanged() {
    if (!_controller.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _tabBody(ArenaTab tab) => switch (tab) {
        ArenaTab.leaderboard => const LeaderboardTab(),
        ArenaTab.history => const HistoryTab(),
        // Part 5 swaps in its challenges widget here.
        ArenaTab.challenges => const _ComingSoon(
            icon: Icons.sports_kabaddi_outlined,
            title: 'Challenges',
            owner: 'Part 5',
          ),
        // Part 1 swaps in its profile widget here.
        ArenaTab.profile => const _ComingSoon(
            icon: Icons.person_outline,
            title: 'Profile',
            owner: 'Part 1',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= ArenaScreen.railBreakpoint;
    final views = TabBarView(
      controller: _controller,
      // On the rail layout, tabs change from the rail only.
      physics: wide ? const NeverScrollableScrollPhysics() : null,
      children: [for (final d in _destinations) _tabBody(d.tab)],
    );

    final back = IconButton(
      tooltip: 'Home',
      icon: const Icon(Icons.home_outlined),
      onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home),
    );

    if (!wide) {
      return Scaffold(
        appBar: AppBar(
          leading: back,
          title: const Text('Leaderboards & Profile'),
          bottom: TabBar(
            controller: _controller,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final d in _destinations) Tab(icon: Icon(d.icon), text: d.label),
            ],
          ),
        ),
        body: views,
      );
    }

    return Scaffold(
      appBar: AppBar(leading: back, title: const Text('Leaderboards & Profile')),
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _controller.index,
              onDestinationSelected: _controller.animateTo,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: views),
          ],
        ),
      ),
    );
  }
}

/// Stand-in for a tab another part hasn't built yet.
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.title, required this.owner});

  final IconData icon;
  final String title;
  final String owner;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            SizedBox(height: spacing.md),
            Text('$title – built by $owner', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
