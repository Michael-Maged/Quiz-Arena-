/// The signed-in player (or a guest).
class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.nickname,
    this.isGuest = false,
  });

  final String uid;
  final String nickname;

  /// Guests can play solo and pass-and-play, but not challenges or leaderboards.
  final bool isGuest;

  Map<String, Object?> toMap() =>
      {'uid': uid, 'nickname': nickname, 'isGuest': isGuest};

  factory PlayerProfile.fromMap(Map<String, Object?> map) => PlayerProfile(
        uid: map['uid'] as String,
        nickname: map['nickname'] as String,
        isGuest: map['isGuest'] as bool? ?? false,
      );
}
