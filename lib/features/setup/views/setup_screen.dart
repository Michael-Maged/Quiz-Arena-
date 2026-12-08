import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/voice/voice_command_button.dart';
import '../view_models/setup_view_model.dart';
import 'setup_sections.dart';

/// Screen 3, Game Setup: category, difficulty, number of questions and, for
/// pass-and-play, the players' names. Owner: Part 2.
///
/// Everything picked or typed is kept in [SetupViewModel], so rotating the device
/// keeps it.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.mode = GameMode.solo});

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
      if (mounted) context.read<SetupViewModel>().loadCategories();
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
        actions: const [VoiceCommandButton()],
      ),
      body: SafeArea(
        child: _PhoneLayout(vm: vm, onStart: () => _start(vm)),
      ),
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
        const SetupSectionTitle('Category'),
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
