import 'dart:convert';

/// Test data shaped like real Open Trivia DB answers.

/// Encodes like the API does with `encode=base64`.
String b64(String text) => base64.encode(utf8.encode(text));

/// One item of the `results` list of `/api.php`, as the API sends it.
Map<String, Object?> apiQuestion({
  String category = 'Science: Computers',
  String type = 'multiple',
  String difficulty = 'easy',
  String question = 'What does CPU stand for?',
  String correct = 'Central Processing Unit',
  List<String> incorrect = const [
    'Computer Personal Unit',
    'Central Process Unit',
    'Core Power Unit',
  ],
}) =>
    {
      'type': b64(type),
      'difficulty': b64(difficulty),
      'category': b64(category),
      'question': b64(question),
      'correct_answer': b64(correct),
      'incorrect_answers': [for (final a in incorrect) b64(a)],
    };
