import 'dart:convert';

import '../../../core/contracts/models/enums.dart';
import '../../../core/contracts/models/question.dart';

/// One question as the Open Trivia DB sends it, already decoded
/// (DTO = Data Transfer Object).
///
/// We ask for `encode=base64`, so every text field arrives base64-encoded:
/// `"V2hhdCBpcyAyKzI/"` instead of `"What is 2+2?"`. [QuestionDto.fromJson]
/// decodes them. (Without encoding the API sends HTML codes like `&quot;`.)
class QuestionDto {
  const QuestionDto({
    required this.category,
    required this.type,
    required this.difficulty,
    required this.text,
    required this.correctAnswer,
    required this.incorrectAnswers,
  });

  /// Reads one item of the `results` list and decodes every text field.
  factory QuestionDto.fromJson(Map<String, Object?> json) => QuestionDto(
        category: decode(json['category'] as String),
        type: decode(json['type'] as String),
        difficulty: decode(json['difficulty'] as String),
        text: decode(json['question'] as String),
        correctAnswer: decode(json['correct_answer'] as String),
        incorrectAnswers: [
          for (final answer in json['incorrect_answers'] as List<Object?>)
            decode(answer as String),
        ],
      );

  /// Reads the `results` list of an `/api.php` answer.
  static List<QuestionDto> listFromJson(Map<String, Object?> json) {
    final items = json['results'] as List<Object?>;
    return [
      for (final item in items) QuestionDto.fromJson(item as Map<String, Object?>),
    ];
  }

  /// base64 text → bytes → UTF-8 text. UTF-8 matters: "Pokémon" has a 2-byte "é".
  /// Throws a [FormatException] if [value] isn't valid base64.
  static String decode(String value) => utf8.decode(base64.decode(value));

  /// The category name, for example "Science: Computers". (The API sends the
  /// name, not the id.)
  final String category;

  /// `multiple` (4 answers) or `boolean` (true / false).
  final String type;

  /// `easy`, `medium` or `hard`.
  final String difficulty;
  final String text;
  final String correctAnswer;
  final List<String> incorrectAnswers;

  /// Our shared [Question] needs exactly 3 wrong answers, so only these can be used.
  bool get isMultipleChoice => type == 'multiple' && incorrectAnswers.length == 3;

  /// A stable id: the same question always gets the same id, on every phone and
  /// after every download. The cache uses it to never store a question twice.
  /// The answer is part of it, so two questions with the same wording but
  /// different answers stay different.
  String get id => 'q${_fnv1a64('$text\n$correctAnswer')}';

  /// The shared model the rest of the app uses. [categoryId] comes from the
  /// request (the API only sends the category's name).
  Question toQuestion({int? categoryId}) => Question(
        id: id,
        categoryId: categoryId,
        difficulty: Difficulty.tryParse(difficulty) ?? Difficulty.medium,
        text: text,
        correctAnswer: correctAnswer,
        incorrectAnswers: incorrectAnswers,
      );

  /// FNV-1a, a short and well-known hash: for each byte, XOR it in, then
  /// multiply by a fixed prime. 64 bits written as 16 hex digits.
  /// (On phones a Dart `int` is 64 bits and the multiplication simply wraps.)
  static String _fnv1a64(String input) {
    var hash = 0xcbf29ce484222325; // FNV offset basis
    for (final byte in utf8.encode(input)) {
      hash ^= byte;
      hash *= 0x100000001b3; // FNV prime
    }
    // Print the two 32-bit halves, so a "negative" int still gives 16 hex digits.
    final high = (hash >>> 32).toRadixString(16).padLeft(8, '0');
    final low = (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
    return '$high$low';
  }
}
