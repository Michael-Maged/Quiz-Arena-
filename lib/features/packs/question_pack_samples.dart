class QuestionPackSummary {
  const QuestionPackSummary({
    required this.id,
    required this.title,
    required this.questionCount,
  });

  final String id;
  final String title;
  final int questionCount;
}

abstract final class QuestionPackSamples {
  static const myPacks = [
    QuestionPackSummary(
      id: 'space-explorer',
      title: 'Space Explorer',
      questionCount: 12,
    ),
    QuestionPackSummary(
      id: 'world-capitals',
      title: 'World Capitals',
      questionCount: 8,
    ),
  ];

  static const importedPacks = [
    QuestionPackSummary(
      id: 'ancient-civilizations',
      title: 'Ancient Civilizations',
      questionCount: 15,
    ),
    QuestionPackSummary(
      id: 'science-mix',
      title: 'Science Mix',
      questionCount: 10,
    ),
  ];
}
