import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/voice_service.dart';
import '../../../core/voice/voice_commands.dart';
import '../../../core/voice/voice_settings.dart';
import '../view_models/setup_view_model.dart';

/// The mic button on Setup. Owner: Part 2.
///
/// Like Part 1's `VoiceCommandButton`, it listens once with [VoiceService], but it
/// first understands Setup commands: "twenty questions", "hard", "pass and play",
/// "start". Anything else goes to Part 1's commands ("open leaderboard").
///
/// The understanding is in [SetupViewModel.applyVoiceCommand]; this widget only
/// listens, shows the answer and says it aloud.
class SetupVoiceButton extends StatefulWidget {
  const SetupVoiceButton({super.key, required this.onStart});

  /// The same action as the Start button.
  final VoidCallback onStart;

  static const hint = 'Try "twenty questions", "hard" or "start"';

  @override
  State<SetupVoiceButton> createState() => _SetupVoiceButtonState();
}

class _SetupVoiceButtonState extends State<SetupVoiceButton> {
  bool _listening = false;

  void _show(String message, {Duration duration = const Duration(seconds: 3)}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: duration));
  }

  Future<void> _listen() async {
    if (_listening) return;
    if (!context.read<VoiceSettings>().enabled) {
      return _show('Voice is off. Turn it on in Profile & settings');
    }
    final voice = context.read<VoiceService>();
    final vm = context.read<SetupViewModel>();

    setState(() => _listening = true);
    // Stays up while listening; replaced by the answer below.
    _show('Listening… ${SetupVoiceButton.hint}', duration: const Duration(seconds: 30));

    String? heard;
    try {
      heard = await voice.listen();
    } catch (_) {
      heard = null; // microphone refused or unavailable: same as hearing nothing
    }
    if (!mounted) return;
    setState(() => _listening = false);

    if (heard == null || heard.trim().isEmpty) {
      return _show("Didn't catch that. Tap the mic and try again");
    }

    // 1. A Setup command?
    final reply = vm.applyVoiceCommand(heard);
    if (reply != null) {
      voice.speak(reply.message); // spoken feedback, no need to wait
      if (reply.start) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        widget.onStart();
      } else {
        _show(reply.message);
      }
      return;
    }

    // 2. One of Part 1's commands, to open another screen?
    final command = VoiceCommands.match(heard);
    if (command == null) {
      return _show('"$heard" is not a command. ${SetupVoiceButton.hint}');
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    voice.speak('Opening ${command.name}');
    if (command.route == Routes.home) {
      context.go(command.route);
    } else {
      context.push(command.route);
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
    return IconButton(
      key: const ValueKey('setup-voice'),
      tooltip: 'Voice command',
      icon: const Icon(Icons.mic_none),
      onPressed: _listen,
    );
  }
}
