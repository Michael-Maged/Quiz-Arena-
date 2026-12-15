import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/voice/voice_settings.dart';
import '../logic/game_state.dart';
import '../logic/lifelines.dart';
import '../models/game_question.dart';
import '../view_models/game_view_model.dart';
import 'pass_phone_screen.dart';
import 'widgets/answer_option.dart';
import 'widgets/question_panels.dart';
import 'widgets/safe_voice.dart';
import 'widgets/voice_answer_buttons.dart';

/// Screen 4, Question: number (3 / 10), the question, 4 answer options, countdown,
/// score and streak, 50/50 and Skip, the mic and "read aloud". Owner: Part 3.
///
/// - **Phone (narrower than [wideBreakpoint])**: one column, the options under the
///   question.
/// - **Tablet portrait**: the options in a 2×2 grid under the question.
/// - **Landscape** (wide and wider than tall): question on the left, 2×2 grid on the
///   right.
///
/// All the state is in [GameViewModel], which is created at the `/game` route above
/// this screen. Rotating only rebuilds the layout: the question, the score and the time
/// left stay the same.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({super.key});

  static const wideBreakpoint = 600.0;

  /// The 2×2 grid never gets taller than this, so options stay button-sized.
  static const maxGridHeight = 320.0;

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  late final GameViewModel _vm;
  late final VoiceService _voice;

  /// The [GameViewModel.turn] whose question can be answered right now; `null` while
  /// the answer is shown and between players.
  int? _openTurn;

  /// `true` once this screen is on its way out (to Results, or the player quit). It
  /// stays on screen during the page transition, but must not speak any more.
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _vm = context.read<GameViewModel>();
    _voice = context.read<VoiceService>();
    _vm.addListener(_onGameChanged);
    _followQuestion(); // preset questions are ready before this screen listens
  }

  @override
  void dispose() {
    _vm.removeListener(_onGameChanged);
    if (!_left) _voice.stopSafely();
    super.dispose();
  }

  /// Keeps the voice in step with the question, and opens Results at the end.
  void _onGameChanged() {
    if (_left) return;
    _followQuestion();

    final outcome = _vm.outcome;
    if (_vm.state == GameState.finished && outcome != null) {
      _left = true;
      _voice.stopSafely();
      context.pushReplacement(Routes.results, extra: outcome);
    }
  }

  /// Stops the voice when a question is over (answered, time ran out, skipped), and
  /// reads the next one when it appears.
  ///
  /// Once per player turn: a rebuild or a rotation changes nothing here. On the "Pass
  /// the phone" screen no question is open, so the next player can't hear it early.
  void _followQuestion() {
    final turn = _vm.canAnswer ? _vm.turn : null;
    if (turn == _openTurn) return;
    final stopped = _openTurn == null ? null : _voice.stopSafely();
    _openTurn = turn;
    if (turn != null) _readAloud(turn, after: stopped);
  }

  /// Reads the question of [turn] aloud if voice is on. Waits until the question
  /// before it has stopped, so the two never overlap.
  Future<void> _readAloud(int turn, {Future<void>? after}) async {
    if (!context.read<VoiceSettings>().enabled) return;
    if (after != null) {
      await after;
      if (!mounted || _left || turn != _openTurn) return;
    }
    await _voice.speakSafely(_vm.spokenQuestion);
  }

  bool get _inMatch =>
      _vm.state == GameState.playing || _vm.state == GameState.passingPhone;

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the game?'),
        content: const Text('Your answers in this match will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _leave();
  }

  void _leave() {
    setState(() => _left = true); // also removes the mic, so a late answer is ignored
    _vm.quit();
    _voice.stopSafely();
    ScaffoldMessenger.of(context).hideCurrentSnackBar(); // "Sorry…", "Voice is off…"
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GameViewModel>();
    final passing = vm.state == GameState.passingPhone;

    return PopScope(
      canPop: !_inMatch,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Leave the game',
            icon: const Icon(Icons.close),
            onPressed: _inMatch ? _confirmLeave : _leave,
          ),
          title: Text(
            passing || vm.questionCount == 0
                ? 'Quiz Arena'
                : 'Question ${vm.questionNumber} / ${vm.questionCount}',
          ),
          actions: [
            if (vm.state == GameState.playing && !_left) ...[
              const ReadAloudButton(),
              const VoiceAnswerButton(),
            ],
          ],
        ),
        body: SafeArea(child: _body(context, vm)),
      ),
    );
  }

  Widget _body(BuildContext context, GameViewModel vm) {
    switch (vm.state) {
      case GameState.setup:
        return vm.error != null
            ? _LoadError(message: vm.error!, onRetry: vm.load)
            : const _Loading();
      case GameState.passingPhone:
        final next = vm.nextPlayer!;
        return PassPhoneView(
          playerName: next.name,
          playerNumber: vm.players.indexOf(next) + 1,
          playerCount: vm.players.length,
          onReady: vm.ready,
        );
      case GameState.finished:
        return const _Loading();
      case GameState.playing:
        return AbsorbPointer(
          absorbing: _justReady(vm),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= QuestionScreen.wideBreakpoint;
              if (!wide) return _PhoneLayout(vm: vm);
              final landscape = constraints.maxWidth > constraints.maxHeight;
              return landscape ? _LandscapeLayout(vm: vm) : _TabletPortraitLayout(vm: vm);
            },
          ),
        );
    }
  }

  /// The next player tapped Ready a moment ago. The second tap of a double tap would
  /// land on the answer that is now under the finger, so it is ignored.
  bool _justReady(GameViewModel vm) =>
      vm.currentPlayer != vm.players.first &&
      vm.questionNumber == 1 &&
      vm.canAnswer &&
      vm.questionTime - vm.timeLeft < kDoubleTapTimeout;
}

// ------------------------------------------------------------------ layouts

/// Phone portrait: status, question and the four options in one column; lifelines at
/// the bottom.
class _PhoneLayout extends StatelessWidget {
  const _PhoneLayout({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final options = _optionWidgets(vm, fill: false);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.sm, spacing.md, 0),
          child: _StatusPanel(vm: vm),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: [
              _questionCard(vm),
              SizedBox(height: spacing.md),
              Column(
                key: const ValueKey('options-column'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0) SizedBox(height: spacing.sm),
                    options[i],
                  ],
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, 0, spacing.md, spacing.md),
          child: _lifelines(vm),
        ),
      ],
    );
  }
}

/// Tablet portrait: status and question on top, the 2×2 grid under them.
class _TabletPortraitLayout extends StatelessWidget {
  const _TabletPortraitLayout({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusPanel(vm: vm),
          SizedBox(height: spacing.md),
          Flexible(child: SingleChildScrollView(child: _questionCard(vm))),
          SizedBox(height: spacing.lg),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: QuestionScreen.maxGridHeight),
                child: _OptionsGrid(vm: vm),
              ),
            ),
          ),
          SizedBox(height: spacing.md),
          _lifelines(vm),
        ],
      ),
    );
  }
}

/// Landscape (phone or tablet): question, status and lifelines on the left, the
/// 2×2 grid on the right.
class _LandscapeLayout extends StatelessWidget {
  const _LandscapeLayout({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Padding(
      padding: EdgeInsets.all(spacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatusPanel(vm: vm),
                  SizedBox(height: spacing.md),
                  _questionCard(vm),
                  SizedBox(height: spacing.md),
                  _lifelines(vm),
                ],
              ),
            ),
          ),
          SizedBox(width: spacing.lg),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: QuestionScreen.maxGridHeight),
                child: _OptionsGrid(vm: vm),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- pieces

/// Timer, score and streak (and whose turn it is in pass-and-play).
class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final player = vm.currentPlayer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GameTimerBar(secondsLeft: vm.secondsLeft, fraction: vm.timeFraction),
        SizedBox(height: context.spacing.sm),
        ScoreStreakRow(
          score: player.score,
          streak: player.streak,
          playerName: vm.isPassAndPlay ? player.name : null,
        ),
      ],
    );
  }
}

/// The four options as a 2×2 grid that fills the space it is given.
class _OptionsGrid extends StatelessWidget {
  const _OptionsGrid({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final gap = context.spacing.sm;
    final options = _optionWidgets(vm, fill: true);
    Widget row(int first) => Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: options[first]),
              SizedBox(width: gap),
              Expanded(child: options[first + 1]),
            ],
          ),
        );
    return Column(
      key: const ValueKey('options-grid'),
      children: [row(0), SizedBox(height: gap), row(2)],
    );
  }
}

Widget _questionCard(GameViewModel vm) =>
    QuestionCard(question: vm.currentQuestion!.question, feedback: _feedback(vm));

Widget _lifelines(GameViewModel vm) => LifelineBar(
      onFiftyFifty: vm.canUse(Lifeline.fiftyFifty) ? _thisTurn(vm, vm.useFiftyFifty) : null,
      onSkip: vm.canUse(Lifeline.skip) ? _thisTurn(vm, vm.skip) : null,
    );

/// [action] for the question on the screen. After Skip the next question has started
/// before it is drawn: a second tap in that moment was not meant for it.
VoidCallback _thisTurn(GameViewModel vm, VoidCallback action) {
  final turn = vm.turn;
  return () {
    if (vm.turn == turn) action();
  };
}

/// "+315 points", "Wrong answer", "Time's up!" once the question is answered.
String? _feedback(GameViewModel vm) {
  if (vm.phase != QuestionPhase.answered) return null;
  if (vm.lastAnswerCorrect == true) return '+${vm.lastPoints} points';
  return vm.chosenIndex == null ? "Time's up! 0 points" : 'Wrong answer. 0 points';
}

/// The same [AnswerOption] widgets for both layouts.
List<Widget> _optionWidgets(GameViewModel vm, {required bool fill}) {
  final question = vm.currentQuestion!;
  return [
    for (var i = 0; i < question.options.length; i++)
      AnswerOption(
        key: ValueKey('answer-option-$i'),
        letter: GameViewModel.optionLetter(i),
        text: question.options[i],
        state: _stateOf(vm, question, i),
        onTap: vm.canAnswer ? _thisTurn(vm, () => vm.answer(i)) : null,
        fill: fill,
      ),
  ];
}

AnswerOptionState _stateOf(GameViewModel vm, GameQuestion question, int index) {
  if (vm.hiddenOptions.contains(index)) return AnswerOptionState.hidden;
  if (vm.phase == QuestionPhase.showing) return AnswerOptionState.idle;
  if (question.isCorrect(index)) return AnswerOptionState.correct;
  if (vm.chosenIndex == index) return AnswerOptionState.wrong;
  return AnswerOptionState.faded;
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          SizedBox(height: context.spacing.md),
          Text('Getting the questions ready…', style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: spacing.xl, color: Theme.of(context).colorScheme.error),
            SizedBox(height: spacing.md),
            Text(message, textAlign: TextAlign.center),
            SizedBox(height: spacing.md),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
