import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../contracts/voice_service.dart';
import 'voice_commands.dart';
import 'voice_settings.dart';

/// The mic button for voice commands on the main screens. Owner: Part 1.
///
/// Tap it, say a command ("open leaderboard", "start solo game", ...) and it opens
/// that screen. While listening the button is filled and a "Listening…" message
/// shows. If nothing matches, it says so with an example.
///
/// **For the other parts**: put it in your screen's app bar, nothing else is needed
/// (it reads `VoiceService` and `VoiceSettings` from the providers):
/// ```dart
/// AppBar(title: const Text('Game setup'), actions: const [VoiceCommandButton()])
/// ```
class VoiceCommandButton extends StatefulWidget {
  const VoiceCommandButton({super.key});

  @override
  State<VoiceCommandButton> createState() => _VoiceCommandButtonState();
}

class _VoiceCommandButtonState extends State<VoiceCommandButton> {
  bool _listening = false;

  void _say(String message, {Duration duration = const Duration(seconds: 3)}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: duration));
  }

  Future<void> _listen() async {
    if (_listening) return;
    if (!context.read<VoiceSettings>().enabled) {
      return _say('Voice is off. Turn it on in Profile & settings');
    }
    final voice = context.read<VoiceService>();

    setState(() => _listening = true);
    // Stays up while listening; replaced by the result below.
    _say('Listening… ${VoiceCommands.hint}', duration: const Duration(seconds: 30));

    String? heard;
    try {
      heard = await voice.listen();
    } catch (_) {
      heard = null; // microphone refused or unavailable: same as hearing nothing
    }
    if (!mounted) return;
    setState(() => _listening = false);

    if (heard == null || heard.trim().isEmpty) {
      return _say("Didn't catch that. Tap the mic and try again");
    }
    final command = VoiceCommands.match(heard);
    if (command == null) {
      return _say('"$heard" is not a command. ${VoiceCommands.hint}');
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    voice.speak('Opening ${command.name}'); // spoken feedback, no need to wait
    // Home is the root: go there instead of stacking another copy.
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
      tooltip: 'Voice command',
      icon: const Icon(Icons.mic_none),
      onPressed: _listen,
    );
  }
}
