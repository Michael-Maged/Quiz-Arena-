import 'models/player_profile.dart';

/// Sign-in and the current player. Owner: Part 1. Used by everyone.
abstract interface class AuthRepository {
  /// The signed-in player, or `null` when nobody is signed in.
  PlayerProfile? get currentPlayer;

  /// Emits whenever the player signs in or out.
  Stream<PlayerProfile?> authChanges();

  Future<PlayerProfile> signIn({required String email, required String password});

  Future<PlayerProfile> register({
    required String email,
    required String password,
    required String nickname,
  });

  Future<void> sendPasswordReset(String email);

  Future<PlayerProfile> signInAsGuest();

  Future<void> signOut();
}
