import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/packs/logic/question_validator.dart';

void main() {
  group('QuestionValidator.validateQuestion', () {
    test('accepts a complete question with one selected correct answer', () {
      final result = QuestionValidator.validateQuestion(
        questionText: '  Which planet is known as the Red Planet? ',
        options: ['Mars', 'Venus', 'Earth', 'Jupiter'],
        correctOption: 0,
      );

      expect(result.isValid, isTrue);
      expect(result.questionError, isNull);
      expect(result.optionErrors, [null, null, null, null]);
      expect(result.correctOptionError, isNull);
    });

    test(
      'reports missing question text, option values, and correct answer',
      () {
        final result = QuestionValidator.validateQuestion(
          questionText: '  ',
          options: ['Mars', '', 'Earth'],
          correctOption: null,
        );

        expect(result.isValid, isFalse);
        expect(result.questionError, 'Write the question.');
        expect(result.optionErrors, [
          null,
          'Option B is empty.',
          null,
          'Option D is empty.',
        ]);
        expect(result.correctOptionError, 'Choose the correct answer.');
        expect(result.hasFourOptions, isFalse);
      },
    );

    test('rejects duplicate options after trimming and ignoring case', () {
      final result = QuestionValidator.validateQuestion(
        questionText: 'Choose one.',
        options: ['Mercury', 'Venus', ' mercury ', 'Earth'],
        correctOption: 1,
      );

      expect(result.optionErrors[2], 'Options A and C are the same.');
      expect(result.isValid, isFalse);
    });

    test('rejects a correct-answer index outside the four options', () {
      final result = QuestionValidator.validateQuestion(
        questionText: 'Choose one.',
        options: ['A', 'B', 'C', 'D'],
        correctOption: 4,
      );

      expect(result.correctOptionError, 'Choose the correct answer.');
      expect(result.isValid, isFalse);
    });
  });

  group('QuestionValidator.validatePackQuestionCount', () {
    test('accepts the minimum and maximum pack sizes', () {
      expect(QuestionValidator.validatePackQuestionCount(5), isNull);
      expect(QuestionValidator.validatePackQuestionCount(50), isNull);
    });

    test('rejects packs outside the allowed size', () {
      expect(
        QuestionValidator.validatePackQuestionCount(4),
        'A pack needs at least 5 questions.',
      );
      expect(
        QuestionValidator.validatePackQuestionCount(51),
        'A pack can have no more than 50 questions.',
      );
    });
  });
}
