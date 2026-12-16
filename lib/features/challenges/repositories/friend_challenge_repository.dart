import '../../../core/contracts/models/challenge.dart';
import '../../../core/contracts/models/player_profile.dart';
import '../../../core/contracts/models/question.dart';

abstract interface class FriendChallengeRepository {
  Future<List<PlayerProfile>> searchPlayers({
    required String nicknamePrefix,
    required String excludingUid,
  });

  Future<Challenge> createChallenge({
    required PlayerProfile fromPlayer,
    required PlayerProfile toPlayer,
    required List<Question> questions,
  });

  Future<Challenge?> getChallenge(String id);

  Future<List<Challenge>> getSentChallenges(String playerUid);

  Future<List<Challenge>> getReceivedChallenges(String playerUid);
}
