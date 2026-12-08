import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/contracts/contracts.dart';
import '../../../../core/voice/voice_settings.dart';
import '../../view_models/game_view_model.dart';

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
              context.read<VoiceService>().speak(vm.spokenQuestion);
            },
    );
  }
}

/// The mic button on the Question screen: answer by voice ("B", "option B", or the
/// answer itself).
///
/// On the other main screens the mic opens screens (`VoiceCommandButton`); here it
/// answers the question, because leaving a match by voice would be a surprise.
class VoiceAnswerButton extends StatefulWidget {
  const VoiceAnswerButton({super.key});

  static const sorry = 'Sorry, say A, B, C or D';

  @override
  State<VoiceAnswerButton> createState() => _VoiceAnswerButtonState();
}

class _VoiceAnswerButtonState extends State<VoiceAnswerButton> {
  bool _listening = false;

  Future<void> _listen() async {
    if (_listening) return;
    if (!context.read<VoiceSettings>().enabled) {
      return _say(context, 'Voice is off. Turn it on in Profile & settings');
    }
    final vm = context.read<GameViewModel>();
    final voice = context.read<VoiceService>();
    final question = vm.currentQuestion;
    if (question == null) return;

    await voice.stop(); // don't hear the question being read aloud
    if (!mounted) return;
    setState(() => _listening = true);
    _say(context, 'Listening… say A, B, C or D', duration: const Duration(seconds: 30));

    String? heard;
    try {
      heard = await voice.listen();
    } catch (_) {
      heard = null; // microphone refused or unavailable: same as hearing nothing
    }
    if (!mounted) return;
    setState(() => _listening = false);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    // The question may have changed (time ran out) while listening.
    if (!identical(vm.currentQuestion, question)) return;
    final index = heard == null ? null : voice.parseAnswer(heard, question.options);
    if (index == null || !vm.answer(index)) {
      voice.speak(VoiceAnswerButton.sorry);
      _say(context, VoiceAnswerButton.sorry);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_listening) {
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
