import 'package:flutter/foundation.dart';

import '../contracts/voice_service.dart';

/// Prints instead of speaking and "hears" [nextHeard]. Replaced by Part 1's real version.
class FakeVoiceService implements VoiceService {
  String? nextHeard;

  @override
  Future<void> speak(String text) async => debugPrint('[FakeVoice] speak: $text');

  @override
  Future<void> stop() async {}

  @override
  Future<String?> listen() async => nextHeard;

  /// Very small version: understands only a single letter A–D.
  @override
  int? parseAnswer(String spoken, List<String> options) {
    const letters = ['a', 'b', 'c', 'd'];
    final index = letters.indexOf(spoken.trim().toLowerCase());
    return index >= 0 && index < options.length ? index : null;
  }
}
