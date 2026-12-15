/// Turns a spoken answer into the index of the chosen option. Owner: Part 1.
///
/// | Player says                           | Result |
/// |---------------------------------------|--------|
/// | "A", "option A", "answer a", "letter A" | 0    |
/// | "B", "be", "bee"                      | 1      |
/// | "C", "see", "sea"                     | 2      |
/// | "D", "dee"                            | 3      |
/// | "Paris" (and option C is "Paris")     | 2      |
/// | "um I don't know"                     | `null` → ask again |
///
/// Speech recognition often writes "see" or "be" instead of the letter, which is why
/// the sound-alikes are needed.
abstract final class VoiceAnswerParser {
  /// Words that carry no meaning in an answer: "option B please" → "b".
  static const _fillers = {
    'option', 'answer', 'letter', 'the', 'is', 'its', 'it', 's', 'i', 'say', 'pick',
    'choose', 'choice', 'my', 'please', 'um', 'uh', 'think', 'go', 'with', 'for',
  };

  /// Letters and what speech recognition writes for them.
  static const _letters = {
    'a': 0, 'ay': 0, 'eh': 0,
    'b': 1, 'be': 1, 'bee': 1,
    'c': 2, 'see': 2, 'sea': 2, 'si': 2,
    'd': 3, 'dee': 3, 'de': 3,
  };

  /// Shorter spoken text than this is never compared with option text by
  /// "contains", so a stray "a" doesn't match every option with an "a" in it.
  static const _minContainsLength = 3;

  /// The option index 0–3 for [spoken], or `null` when it can't be understood.
  static int? parse(String spoken, List<String> options) {
    final said = _normalize(spoken);
    if (said.isEmpty) return null;
    final texts = [for (final o in options) _normalize(o)];

    // 1. The whole answer text, exactly: wins even over a letter sound-alike, so an
    //    option called "Sea" is chosen by saying "sea".
    final exact = texts.indexOf(said);
    if (exact >= 0) return exact;

    // 2. A letter, once the filler words are gone: "option b please" → "b".
    final words = said.split(' ').where((w) => !_fillers.contains(w)).toList();
    if (words.length == 1) {
      final index = _letters[words.single];
      if (index != null) return index < options.length ? index : null;
    }

    // 3. The answer text inside a sentence ("I think it's Paris"), or part of a
    //    long option ("Shakespeare" for "William Shakespeare"). Only when exactly
    //    one option matches; otherwise it is a guess, so ask again.
    final meaning = words.join(' ');
    if (meaning.length < _minContainsLength) return null;
    final matches = <int>[
      for (var i = 0; i < texts.length; i++)
        if (texts[i].isNotEmpty &&
            (_containsWords(said, texts[i]) || _containsWords(texts[i], meaning)))
          i,
    ];
    return matches.length == 1 ? matches.single : null;
  }

  /// Whether [text] holds [part] as whole words.
  static bool _containsWords(String text, String part) => ' $text '.contains(' $part ');

  /// Lowercase, punctuation turned into spaces, single spaces.
  static String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
