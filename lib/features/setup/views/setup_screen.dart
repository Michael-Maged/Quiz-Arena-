import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/setup_view_model.dart';
import 'setup_sections.dart';
import 'setup_voice_button.dart';

/// Screen 3, Game Setup: category, difficulty, number of questions and, for
/// pass-and-play, the players' names. Owner: Part 2.
///
/// - Phone (narrow): one scrolling column, the categories as chips.
/// - Tablet / landscape ([wideBreakpoint] or wider): the categories as a grid on the
///   left, the other options and "Start" on the right.
///
/// Everything picked or typed is kept in [SetupViewModel], so rotating the device
/// (which swaps the two layouts) keeps it.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.mode = GameMode.solo});

  static const wideBreakpoint = 600.0;

  /// From the route query: `?mode=pass` is pass-and-play, anything else is solo.
  static GameMode modeFromQuery(String? value) =>
      value == 'pass' ? GameMode.passAndPlay : GameMode.solo;

  final GameMode mode;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  @override
  void initState() {
    super.initState();
    context.read<SetupViewModel>().open(widget.mode);
    // After the first frame: loading notifies listeners, which can't happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // force: the internet may have come or gone since Setup was last open.
      if (mounted) context.read<SetupViewModel>().loadCategories(force: true);
    });
  }

  void _start(SetupViewModel vm) {
    final config = vm.buildConfig();
    if (config != null) context.push(Routes.game, extra: config);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Game setup'),
        // Setup's own mic: "twenty questions", "hard", "start".
        actions: [SetupVoiceButton(onStart: () => _start(vm))],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            void onStart() => _start(vm);
            return constraints.maxWidth >= SetupScreen.wideBreakpoint
                ? _WideLayout(vm: vm, onStart: onStart)
                : _PhoneLayout(vm: vm, onStart: onStart);
          },
        ),
      ),
    );
  }
}

/// Tablet / landscape: categories on the left (they take the most room), the
/// options on the right with "Start" always visible at the bottom.
class _WideLayout extends StatelessWidget {
  const _WideLayout({required this.vm, required this.onStart});

  /// The left side gets 3 parts of the width, the right side 2.
  static const categoriesFlex = 3;
  static const optionsFlex = 2;

  final SetupViewModel vm;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Row(
      key: const ValueKey('setup-wide-layout'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: categoriesFlex,
          child: Padding(
            padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.sm, spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CategoryTitle(vm: vm),
                Expanded(
                  child: CategoriesStatus(vm: vm, child: CategoryGrid(vm: vm)),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: optionsFlex,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  key: const ValueKey('setup-options'),
                  padding: EdgeInsets.all(spacing.md),
                  children: [
                    ModePicker(vm: vm),
                    SizedBox(height: spacing.lg),
                    const SetupSectionTitle('Difficulty'),
                    DifficultyPicker(vm: vm),
                    SizedBox(height: spacing.lg),
                    QuestionCountSlider(vm: vm),
                    if (vm.isPassAndPlay) ...[
                      SizedBox(height: spacing.lg),
                      PlayersSection(vm: vm),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.all(spacing.md),
                child: StartButton(vm: vm, onStart: onStart),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Phone: everything in one scrolling column, "Start" at the end.
class _PhoneLayout extends StatelessWidget {
  const _PhoneLayout({required this.vm, required this.onStart});

  final SetupViewModel vm;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return ListView(
      key: const ValueKey('setup-phone-layout'),
      padding: EdgeInsets.all(spacing.md),
      children: [
        ModePicker(vm: vm),
        SizedBox(height: spacing.lg),
        CategoryTitle(vm: vm),
        CategoriesStatus(vm: vm, child: CategoryChips(vm: vm)),
        SizedBox(height: spacing.lg),
        const SetupSectionTitle('Difficulty'),
        DifficultyPicker(vm: vm),
        SizedBox(height: spacing.lg),
        QuestionCountSlider(vm: vm),
        if (vm.isPassAndPlay) ...[
          SizedBox(height: spacing.lg),
          PlayersSection(vm: vm),
        ],
        SizedBox(height: spacing.lg),
        StartButton(vm: vm, onStart: onStart),
      ],
    );
  }
}
