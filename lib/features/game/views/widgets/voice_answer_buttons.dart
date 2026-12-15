import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/contracts/contracts.dart';
import '../../../../core/voice/voice_settings.dart';
import '../../view_models/game_view_model.dart';
import 'safe_voice.dart';

/// Shows a short message at the bottom of the screen.
void _say(BuildContext context, String message, {Duration duration = const Duration(seconds: 3)}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: duration));
}

/// "Read aloud": reads the question and its options with the [VoiceService].
class ReadAloudButton extends StatelessWidget {
  const ReadAloudButton({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GameViewModel>();
    return IconButton(
      tooltip: 'Read aloud',
      icon: const Icon(Icons.volume_up_outlined),
      onPressed: vm.currentQuestion == null
          ? null
          : () {
              if (!context.read<VoiceSettings>().enabled) {
                return _say(context, 'Voice is off. Turn it on in Profile & settings');
              }
              context.read<VoiceService>().speakSafely(vm.spokenQuestion);
            },
    );
  }
}

/// The mic button on the Question screen: answer by voice ("B", "option B", or the
/// answer itself).
///
/// On the other main screens the mic opens screens (`VoiceCommandButton`); here it
/// answers the question, because leaving a match by voice would be a surprise.
///
/// Listening belongs to one question. [VoiceService] can't cancel `listen()`, so when
/// that question is over (answered, time ran out, skipped) the button forgets about it:
/// "Listening…" disappears, and whatever is heard later is ignored.
class VoiceAnswerButton extends StatefulWidget {
  const VoiceAnswerButton({super.key});

  static const sorry = 'Sorry, say A, B, C or D';

  @override
  State<VoiceAnswerButton> createState() => _VoiceAnswerButtonState();
}

class _VoiceAnswerButtonState extends State<VoiceAnswerButton> {
  late final GameViewModel _vm;

  /// The [GameViewModel.turn] being listened for, or `null` when not listening.
  int? _listeningTurn;

  @override
  void initState() {
    super.initState();
    _vm = context.read<GameViewModel>();
    _vm.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _vm.removeListener(_onGameChanged);
    super.dispose();
  }

  void _onGameChanged() {
    if (_listeningTurn == null) return;
    if (!_vm.canAnswer || _vm.turn != _listeningTurn) _endListening();
  }

  void _endListening() {
    setState(() => _listeningTurn = null);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  Future<void> _listen() async {
    if (_listeningTurn != null || !_vm.canAnswer) return;
    if (!context.read<VoiceSettings>().enabled) {
      return _say(context, 'Voice is off. Turn it on in Profile & settings');
    }
    final voice = context.read<VoiceService>();
    final turn = _vm.turn;
    final options = _vm.currentQuestion!.options;

    setState(() => _listeningTurn = turn);
    await voice.stopSafely(); // don't hear the question being read aloud
    if (!mounted || _listeningTurn != turn) return;
    _say(context, 'Listening… say A, B, C or D', duration: const Duration(seconds: 30));

    String? heard;
    try {
      heard = await voice.listen();
    } catch (_) {
      heard = null; // microphone refused or unavailable: same as hearing nothing
    }
    if (!mounted || _listeningTurn != turn) return; // too late: that question is over
    _endListening();

    final index = heard == null ? null : voice.parseAnswer(heard, options);
    if (index == null || !_vm.answer(index)) {
      voice.speakSafely(VoiceAnswerButton.sorry);
      _say(context, VoiceAnswerButton.sorry);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_listeningTurn != null) {
      return IconButton.filled(
        tooltip: 'Listening…',
        icon: const Icon(Icons.mic),
        onPressed: null,
      );
    }
    final vm = context.watch<GameViewModel>();
    return IconButton(
      tooltip: 'Answer by voice',
      icon: const Icon(Icons.mic_none),
      onPressed: vm.canAnswer ? _listen : null,
    );
  }
}
