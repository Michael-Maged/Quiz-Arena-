import '../../../core/contracts/contracts.dart';
import 'setup_view_model.dart';

/// What the player said on Setup, understood. Owner: Part 2.
///
/// One sentence can hold several parts: "twenty hard questions and start" gives
/// [count] 20, [difficulty] hard and [start]. Fields not said stay `null` / `false`.
class SetupVoiceCommand {
  const SetupVoiceCommand({this.count, this.difficulty, this.mode, this.start = false});

  final int? count;
  final DifficultyOption? difficulty;
  final GameMode? mode;
  final bool start;

  /// Nothing understood: not a Setup command.
  bool get isEmpty => count == null && difficulty == null && mode == null && !start;

  /// Understands (whole words, any order, upper or lower case):
  /// - a number, as digits ("20") or words ("twenty", "twenty-five");
  /// - "easy", "medium", "hard", "any difficulty";
  /// - "solo", "pass and play", "multiplayer";
  /// - "start", "begin", "go".
  static SetupVoiceCommand parse(String spoken) {
    final words = _words(spoken);
    final text = ' ${words.join(' ')} ';
    bool says(String phrase) => text.contains(' $phrase ');

    return SetupVoiceCommand(
      count: _number(words),
      difficulty: _difficulty(says),
      mode: _mode(says),
      start: says('start') || says('begin') || says('go'),
    );
  }

  static DifficultyOption? _difficulty(bool Function(String phrase) says) {
    if (says('any difficulty') || says('any level')) return DifficultyOption.any;
    if (says('easy')) return DifficultyOption.easy;
    if (says('medium')) return DifficultyOption.medium;
    if (says('hard')) return DifficultyOption.hard;
    return null;
  }

  static GameMode? _mode(bool Function(String phrase) says) {
    if (says('pass and play') || says('pass play') || says('multiplayer')) {
      return GameMode.passAndPlay;
    }
    if (says('solo') || says('single player')) return GameMode.solo;
    return null;
  }

  /// Lowercase words, without punctuation. "Twenty-five!" → `[twenty, five]`,
  /// "pass & play" → `[pass, and, play]`.
  static List<String> _words(String spoken) => spoken
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();

  static const _units = {
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7,
    'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13,
    'fourteen': 14, 'fifteen': 15, 'sixteen': 16, 'seventeen': 17,
    'eighteen': 18, 'nineteen': 19,
  };
  static const _tens = {'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50};

  /// The first number said: "20", "ten", "twenty five". `null` if none.
  /// (Speech recognition gives digits or words depending on the phone.)
  static int? _number(List<String> words) {
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      final digits = int.tryParse(word);
      if (digits != null) return digits;
      final tens = _tens[word];
      if (tens != null) {
        // "twenty five": a unit below 10 right after the tens word is added.
        final next = i + 1 < words.length ? _units[words[i + 1]] : null;
        return tens + (next != null && next < 10 ? next : 0);
      }
      final unit = _units[word];
      if (unit != null) return unit;
    }
    return null;
  }
}
