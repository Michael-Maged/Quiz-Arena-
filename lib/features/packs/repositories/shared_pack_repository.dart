import '../../../core/contracts/models/question_pack.dart';

abstract interface class SharedPackRepository {
  Future<String> sharePack({
    required String packId,
    required String ownerUid,
    required String ownerNickname,
  });

  Future<QuestionPack> importPack(String shareCode);
}
