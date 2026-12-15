import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/voice/device_voice_service.dart';
import 'package:quiz_arena/core/voice/voice_engines.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';

/// Records what was spoken and when it was stopped.
class _Speech implements SpeechEngine {
  final spoken = <(String, double)>[];
  int stops = 0;
  bool fail = false;

  @override
  Future<void> speak(String text, {required double rate}) async {
    if (fail) throw Exception('no TTS engine');
    spoken.add((text, rate));
  }

  @override
  Future<void> stop() async => stops++;
}

/// Listens until the test answers with [hear] or the service cancels.
class _Listener implements ListenEngine {
  Completer<String?>? _current;
  int cancels = 0;
  bool fail = false;

  bool get listening => _current != null;

  @override
  Future<String?> listen() {
    if (fail) return Future.error(Exception('no recogniser'));
    return (_current = Completer<String?>()).future;
  }

  void hear(String? words) {
    _current?.complete(words);
    _current = null;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    hear(null);
  }
}

void main() {
  late _Speech speech;
  late _Listener listener;
  late VoiceSettings settings;
  late DeviceVoiceService voice;

  setUp(() {
    speech = _Speech();
    listener = _Listener();
    settings = VoiceSettings();
    voice = DeviceVoiceService(settings: settings, speech: speech, listener: listener);
  });

  group('speak', () {
    test('uses the speech rate from the settings', () async {
      await settings.setRate(0.75);
      await voice.speak('What is the capital of France?');

      expect(speech.spoken, [('What is the capital of France?', 0.75)]);
    });

    test('empty text is not spoken', () async {
      await voice.speak('  ');
      expect(speech.spoken, isEmpty);
    });

    test('an engine error stays silent instead of crashing', () async {
      speech.fail = true;
      await expectLater(voice.speak('Hello'), completes);
    });
  });

  group('listen', () {
    test('returns what was heard', () async {
      final heard = voice.listen();
      await pumpEventQueue();
      listener.hear('option B');

      expect(await heard, 'option B');
    });

    test('stops speaking first, so the app does not hear itself', () async {
      final heard = voice.listen();
      await pumpEventQueue();
      expect(speech.stops, 1);
      listener.hear(null);
      await heard;
    });

    test('a recogniser error returns null', () async {
      listener.fail = true;
      expect(await voice.listen(), isNull);
    });
  });

  group('stop', () {
    test('ends a running listen, which returns null', () async {
      final heard = voice.listen();
      await pumpEventQueue();
      expect(listener.listening, isTrue);

      await voice.stop();

      expect(await heard, isNull);
      expect(listener.listening, isFalse);
    });

    test('also stops speaking', () async {
      await voice.stop();
      expect(speech.stops, 1);
      expect(listener.cancels, 1);
    });
  });

  test('parseAnswer understands letters, sound-alikes and answer text', () {
    const options = ['London', 'Berlin', 'Paris', 'Madrid'];
    expect(voice.parseAnswer('option A', options), 0);
    expect(voice.parseAnswer('see', options), 2);
    expect(voice.parseAnswer('Madrid', options), 3);
    expect(voice.parseAnswer('no idea', options), isNull);
  });
}
