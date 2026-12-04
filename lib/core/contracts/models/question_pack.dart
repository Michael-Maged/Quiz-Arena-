import 'question.dart';

/// A custom question pack made by a player.
///
/// Part 5 owns the logic; the fields are agreed in the shared setup.
class QuestionPack {
  const QuestionPack({
    required this.id,
    required this.title,
    required this.questions,
    required this.createdAt,
    required this.updatedAt,
    this.ownerUid,
    this.description,
    this.shareCode,
    this.isImported = false,
  });

  final String id;
  final String? ownerUid;
  final String title;
  final String? description;

  /// 6-character code, `null` until the pack is shared.
  final String? shareCode;
  final bool isImported;
  final List<Question> questions;
  final DateTime createdAt;
  final DateTime updatedAt;
}
