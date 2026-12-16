import '../../../core/contracts/models/question_pack.dart';
import '../../../core/contracts/models/question.dart';

abstract interface class QuestionPackRepository {
  Future<List<QuestionPack>> getPacks({bool? imported});

  Future<QuestionPack?> getPack(String id);

  Future<QuestionPack> createPack({
    required String title,
    String? ownerUid,
    String? description,
    List<Question> questions = const [],
    bool imported = false,
    String? shareCode,
  });

  Future<QuestionPack> updatePack(QuestionPack pack);

  Future<void> deletePack(String id);
}
