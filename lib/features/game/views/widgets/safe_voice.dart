import 'package:flutter/foundation.dart';

import '../../../../core/contracts/contracts.dart';

/// The voice is an extra in the game: when it fails, everything is still on the screen.
/// These never throw; a failure is only logged.
extension SafeVoice on VoiceService {
  Future<void> speakSafely(String text) async {
    try {
      await speak(text);
    } catch (error) {
      debugPrint('Could not speak: $error');
    }
  }

  Future<void> stopSafely() async {
    try {
      await stop();
    } catch (error) {
      debugPrint('Could not stop the voice: $error');
    }
  }
}
