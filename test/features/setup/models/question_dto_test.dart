import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/features/setup/models/question_dto.dart';

import '../api_fixtures.dart';

void main() {
  test('decode turns base64 back into text, UTF-8 included', () {
    expect(QuestionDto.decode('V2hhdCBpcyAyKzI/'), 'What is 2+2?');
    expect(QuestionDto.decode('UG9rw6ltb24='), 'Pokémon');
  });

  test('fromJson decodes the text, the answers and the difficulty', () {
    final dto = QuestionDto.fromJson(apiQuestion());

    expect(dto.text, 'What does CPU stand for?');
    expect(dto.correctAnswer, 'Central Processing Unit');
    expect(dto.incorrectAnswers,
        ['Computer Personal Unit', 'Central Process Unit', 'Core Power Unit']);
    expect(dto.difficulty, 'easy');
    expect(dto.category, 'Science: Computers');
    expect(dto.type, 'multiple');
    expect(dto.isMultipleChoice, isTrue);
  });

  test('quotes and apostrophes come out as real characters, not HTML codes', () {
    final dto = QuestionDto.fromJson(
      apiQuestion(question: 'Who wrote "Hamlet"?', correct: "Shakespeare's"),
    );

    expect(dto.text, 'Who wrote "Hamlet"?');
    expect(dto.correctAnswer, "Shakespeare's");
  });

  test('toQuestion builds the shared model with the requested category id', () {
    final question = QuestionDto.fromJson(apiQuestion(difficulty: 'hard'))
        .toQuestion(categoryId: 18);

    expect(question.categoryId, 18);
    expect(question.difficulty, Difficulty.hard);
    expect(question.text, 'What does CPU stand for?');
    expect(question.correctAnswer, 'Central Processing Unit');
    expect(question.incorrectAnswers, hasLength(3));
  });

  test('an unknown difficulty becomes medium', () {
    final question = QuestionDto.fromJson(apiQuestion(difficulty: 'extreme')).toQuestion();

    expect(question.difficulty, Difficulty.medium);
  });

  test('a true/false question is not multiple choice', () {
    final dto = QuestionDto.fromJson(
      apiQuestion(type: 'boolean', correct: 'True', incorrect: ['False']),
    );

    expect(dto.isMultipleChoice, isFalse);
  });

  group('stable id', () {
    test('the same question always gets the same id', () {
      final first = QuestionDto.fromJson(apiQuestion());
      final again = QuestionDto.fromJson(apiQuestion(difficulty: 'medium'));

      expect(first.id, again.id);
      expect(first.id, matches(RegExp(r'^q[0-9a-f]{16}$')));
    });

    test('a different text or answer gives a different id', () {
      final base = QuestionDto.fromJson(apiQuestion()).id;

      expect(QuestionDto.fromJson(apiQuestion(question: 'What is RAM?')).id, isNot(base));
      expect(QuestionDto.fromJson(apiQuestion(correct: 'Something else')).id, isNot(base));
    });
  });

  test('listFromJson reads every item of results', () {
    final list = QuestionDto.listFromJson({
      'response_code': 0,
      'results': [apiQuestion(), apiQuestion(question: 'What is RAM?')],
    });

    expect(list.map((q) => q.text), ['What does CPU stand for?', 'What is RAM?']);
  });

  test('text that is not base64 throws a FormatException', () {
    expect(
      () => QuestionDto.fromJson({...apiQuestion(), 'question': 'not base64!'}),
      throwsFormatException,
    );
  });
}
