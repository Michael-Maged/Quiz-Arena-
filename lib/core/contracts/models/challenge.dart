import 'question.dart';

enum ChallengeStatus { waitingForSender, pending, completed }

/// A friend challenge: both players answer the exact same [questions].
///
/// Part 5 owns the logic; the fields are agreed in the shared setup.
class Challenge {
  const Challenge({
    required this.id,
    required this.fromUid,
    required this.fromNickname,
    required this.toUid,
    required this.toNickname,
    required this.questions,
    required this.status,
    required this.createdAt,
    this.fromScore,
    this.fromTimeMs,
    this.toScore,
    this.toTimeMs,
    this.completedAt,
  });

  final String id;
  final String fromUid;
  final String fromNickname;
  final String toUid;
  final String toNickname;
  final List<Question> questions;
  final ChallengeStatus status;
  final int? fromScore;
  final int? fromTimeMs;
  final int? toScore;
  final int? toTimeMs;
  final DateTime createdAt;
  final DateTime? completedAt;
}
