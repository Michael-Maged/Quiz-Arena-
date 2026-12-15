import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Speaks text. A thin wrapper around a plugin, so `DeviceVoiceService` can be
/// unit-tested with a fake engine and no phone.
abstract interface class SpeechEngine {
  /// [rate]: 0.5 is normal speed on Android.
  Future<void> speak(String text, {required double rate});

  Future<void> stop();
}

/// Listens once. A thin wrapper around a plugin, like [SpeechEngine].
abstract interface class ListenEngine {
  /// What was said, or `null` when nothing was heard, the microphone was refused
  /// or [cancel] was called.
  Future<String?> listen();

  /// Ends a running [listen] at once; that call then returns `null`.
  Future<void> cancel();
}

/// [SpeechEngine] with `flutter_tts`, in US English.
class FlutterTtsEngine implements SpeechEngine {
  final _tts = FlutterTts();
  bool _ready = false;

  @override
  Future<void> speak(String text, {required double rate}) async {
    if (!_ready) {
      await _tts.setLanguage('en-US');
      _ready = true;
    }
    await _tts.setSpeechRate(rate);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();
}

/// [ListenEngine] with `speech_to_text`.
///
/// The first [listen] initialises the recogniser, which asks for the microphone
/// permission. When it is refused, or the device has no recogniser, every
/// [listen] returns `null`.
class SpeechToTextEngine implements ListenEngine {
  /// Stop after this long even if the player keeps talking.
  static const listenFor = Duration(seconds: 8);

  /// Stop after this much silence.
  static const pauseFor = Duration(seconds: 3);

  final _speech = SpeechToText();
  bool? _available;
  Completer<String?>? _current;
  String _words = '';

  @override
  Future<String?> listen() async {
    _available ??= await _speech.initialize(
      onStatus: _onStatus,
      onError: (_) => _finish(),
    );
    if (!_available!) return null;

    await cancel(); // only one listen at a time
    final done = Completer<String?>();
    _current = done;
    _words = '';
    await _speech.listen(
      onResult: (result) {
        _words = result.recognizedWords;
        if (result.finalResult) _finish();
      },
      listenOptions: SpeechListenOptions(
        listenFor: listenFor,
        pauseFor: pauseFor,
        localeId: 'en_US',
        partialResults: true,
        cancelOnError: true,
      ),
    );
    return done.future;
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus) _finish();
  }

  /// Completes the running listen with the words heard so far.
  void _finish() {
    final done = _current;
    if (done == null || done.isCompleted) return;
    _current = null;
    final words = _words.trim();
    done.complete(words.isEmpty ? null : words);
  }

  @override
  Future<void> cancel() async {
    final done = _current;
    _current = null;
    if (done != null && !done.isCompleted) done.complete(null);
    if (_available ?? false) await _speech.cancel();
  }
}
