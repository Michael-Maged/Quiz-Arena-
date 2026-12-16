const _optionLabels = ['A', 'B', 'C', 'D'];

class QuestionFormValidation {
  const QuestionFormValidation({
    required this.questionError,
    required this.optionErrors,
    required this.correctOptionError,
    required this.hasFourOptions,
  });

  final String? questionError;
  final List<String?> optionErrors;
  final String? correctOptionError;
  final bool hasFourOptions;

  bool get isValid =>
      questionError == null &&
      hasFourOptions &&
      optionErrors.every((error) => error == null) &&
      correctOptionError == null;
}

abstract final class QuestionValidator {
  static const minPackQuestions = 5;
  static const maxPackQuestions = 50;

  static QuestionFormValidation validateQuestion({
    required String questionText,
    required List<String> options,
    required int? correctOption,
  }) {
    final optionErrors = List<String?>.filled(_optionLabels.length, null);
    for (var index = 0; index < _optionLabels.length; index++) {
      if (index >= options.length || options[index].trim().isEmpty) {
        optionErrors[index] = 'Option ${_optionLabels[index]} is empty.';
      }
    }

    for (var index = 0; index < _optionLabels.length; index++) {
      if (index >= options.length || options[index].trim().isEmpty) continue;
      final normalized = options[index].trim().toLowerCase();
      for (var previous = 0; previous < index; previous++) {
        if (previous < options.length &&
            options[previous].trim().isNotEmpty &&
            options[previous].trim().toLowerCase() == normalized) {
          optionErrors[index] =
              'Options ${_optionLabels[previous]} and ${_optionLabels[index]} are the same.';
          break;
        }
      }
    }

    return QuestionFormValidation(
      questionError: questionText.trim().isEmpty ? 'Write the question.' : null,
      optionErrors: List.unmodifiable(optionErrors),
      correctOptionError:
          correctOption == null || correctOption < 0 || correctOption >= 4
          ? 'Choose the correct answer.'
          : null,
      hasFourOptions: options.length == _optionLabels.length,
    );
  }

  static String? validatePackQuestionCount(int count) {
    if (count < minPackQuestions) {
      return 'A pack needs at least $minPackQuestions questions.';
    }
    if (count > maxPackQuestions) {
      return 'A pack can have no more than $maxPackQuestions questions.';
    }
    return null;
  }
}
