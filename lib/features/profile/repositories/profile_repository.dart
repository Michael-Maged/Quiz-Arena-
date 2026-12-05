import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/contracts/contracts.dart';
import '../../auth/data_sources/players_store.dart';

/// The player's avatar: on this device (`players` table) and, for members, in
/// `players/{uid}` in Firestore so it follows them to other devices. Owner: Part 1.
class ProfileRepository {
  ProfileRepository({required this._players, this._firestore});

  final PlayersStore _players;

  /// `null` when Firebase isn't configured: the avatar is then only saved locally.
  final FirebaseFirestore? _firestore;

  Future<String?> avatar(String uid) => _players.avatar(uid);

  /// Saves locally first, so the choice shows at once and survives being offline.
  /// The Firestore copy is best effort: Firestore retries it when back online.
  /// Guests have no Firestore profile, so theirs stays on the device.
  Future<void> setAvatar(PlayerProfile player, String avatar) async {
    await _players.setAvatar(player.uid, avatar);
    final firestore = _firestore;
    if (firestore == null || player.isGuest) return;
    try {
      await firestore.collection('players').doc(player.uid).update({'avatar': avatar});
    } on FirebaseException {
      // Kept locally; the Firestore copy is not essential.
    }
  }
}
