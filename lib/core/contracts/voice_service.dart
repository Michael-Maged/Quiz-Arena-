/// Text-to-speech and speech recognition. Owner: Part 1. Used by Part 3 and the main screens.
abstract interface class VoiceService {
  Future<void> speak(String text);

  Future<void> stop();

  /// Listens once and returns what the player said, or `null` if nothing was heard.
  Future<String?> listen();

  /// Turns a spoken answer ("A", "option B", or the answer text) into the
  /// option index 0–3, or `null` when it can't be understood.
  int? parseAnswer(String spoken, List<String> options);
}
