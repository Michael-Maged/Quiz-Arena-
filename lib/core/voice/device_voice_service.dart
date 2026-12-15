import '../contracts/voice_service.dart';
import 'voice_answer_parser.dart';
import 'voice_engines.dart';
import 'voice_settings.dart';

/// The real [VoiceService]: speaks with text-to-speech and listens with speech
/// recognition. Owner: Part 1. Replaces `FakeVoiceService`.
///
/// - [speak] uses the speech rate from the Profile tab.
/// - [stop] stops speaking **and** ends a running [listen], which then returns
///   `null`. The game calls only `stop()` when a question ends.
/// - A plugin error never reaches the screens: speaking just doesn't happen and
///   listening returns `null` ("Didn't catch that").
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({
    required this._settings,
    SpeechEngine? speech,
    ListenEngine? listener,
  })  : _givenSpeech = speech,
        _givenListener = listener;

  final VoiceSettings _settings;
  final SpeechEngine? _givenSpeech;
  final ListenEngine? _givenListener;

  // Created on first use, so starting the app (or a test) doesn't touch the plugins.
  late final SpeechEngine _speech = _givenSpeech ?? FlutterTtsEngine();
  late final ListenEngine _listener = _givenListener ?? SpeechToTextEngine();

  @override
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _speech.speak(text, rate: _settings.rate);
    } catch (_) {
      // No text-to-speech engine on this device: stay silent.
    }
  }

  @override
  Future<String?> listen() async {
    try {
      await _speech.stop(); // don't let the app hear itself
      return await _listener.listen();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> stop() async {
    // Both, even if one of them fails.
    await Future.wait([
      _speech.stop().catchError((_) {}),
      _listener.cancel().catchError((_) {}),
    ]);
  }

  @override
  int? parseAnswer(String spoken, List<String> options) =>
      VoiceAnswerParser.parse(spoken, options);
}
