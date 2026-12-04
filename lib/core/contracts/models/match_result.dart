import 'game_config.dart';

/// The player's answer to one question.
class AnswerRecord {
  const AnswerRecord({
    required this.questionId,
    required this.questionText,
    required this.correctAnswer,
    required this.chosenAnswer,
    required this.isCorrect,
    required this.timeTakenMs,
    required this.points,
  });

  final String questionId;
  final String questionText;
  final String correctAnswer;

  /// `null` means skipped or the time ran out.
  final String? chosenAnswer;
  final bool isCorrect;
  final int timeTakenMs;
  final int points;

  Map<String, Object?> toMap() => {
        'questionId': questionId,
        'questionText': questionText,
        'correctAnswer': correctAnswer,
        'chosenAnswer': chosenAnswer,
        'isCorrect': isCorrect,
        'timeTakenMs': timeTakenMs,
        'points': points,
      };

  factory AnswerRecord.fromMap(Map<String, Object?> map) => AnswerRecord(
        questionId: map['questionId'] as String,
        questionText: map['questionText'] as String,
        correctAnswer: map['correctAnswer'] as String,
        chosenAnswer: map['chosenAnswer'] as String?,
        isCorrect: map['isCorrect'] as bool,
        timeTakenMs: map['timeTakenMs'] as int,
        points: map['points'] as int,
      );
}

/// The result of one finished match for one player.
class MatchResult {
  const MatchResult({
    required this.matchId,
    required this.config,
    required this.playerUid,
    required this.playerName,
    required this.score,
    required this.answers,
    required this.finishedAt,
  });

  /// UUID created on the device. Used to make uploads idempotent.
  final String matchId;
  final GameConfig config;

  /// `null` for players that are not signed in (pass-and-play guests).
  final String? playerUid;
  final String playerName;
  final int score;
  final List<AnswerRecord> answers;
  final DateTime finishedAt;

  int get correctCount => answers.where((a) => a.isCorrect).length;

  int get totalTimeMs => answers.fold(0, (sum, a) => sum + a.timeTakenMs);

  Map<String, Object?> toMap() => {
        'matchId': matchId,
        'config': config.toMap(),
        'playerUid': playerUid,
        'playerName': playerName,
        'score': score,
        'answers': answers.map((a) => a.toMap()).toList(),
        'finishedAt': finishedAt.millisecondsSinceEpoch,
      };

  factory MatchResult.fromMap(Map<String, Object?> map) => MatchResult(
        matchId: map['matchId'] as String,
        config: GameConfig.fromMap(Map<String, Object?>.from(map['config'] as Map)),
        playerUid: map['playerUid'] as String?,
        playerName: map['playerName'] as String,
        score: map['score'] as int,
        answers: (map['answers'] as List)
            .map((a) => AnswerRecord.fromMap(Map<String, Object?>.from(a as Map)))
            .toList(),
        finishedAt: DateTime.fromMillisecondsSinceEpoch(map['finishedAt'] as int),
      );
}
