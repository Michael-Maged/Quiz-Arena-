import 'dart:async';

import '../contracts/contracts.dart';

/// Pretends to sign in. Starts signed in as [defaultPlayer] so every screen can be
/// reached during development. Replaced by Part 1's Firebase version.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({PlayerProfile? signedInAs = defaultPlayer})
      : _current = signedInAs;

  static const defaultPlayer = PlayerProfile(uid: 'fake-uid', nickname: 'Tester');

  PlayerProfile? _current;
  final _changes = StreamController<PlayerProfile?>.broadcast();

  @override
  PlayerProfile? get currentPlayer => _current;

  @override
  Stream<PlayerProfile?> authChanges() async* {
    yield _current;
    yield* _changes.stream;
  }

  void _set(PlayerProfile? player) {
    _current = player;
    _changes.add(player);
  }

  @override
  Future<PlayerProfile> signIn({required String email, required String password}) async {
    final player = PlayerProfile(uid: 'fake-${email.hashCode}', nickname: email.split('@').first);
    _set(player);
    return player;
  }

  @override
  Future<PlayerProfile> register({
    required String email,
    required String password,
    required String nickname,
  }) async {
    final player = PlayerProfile(uid: 'fake-${email.hashCode}', nickname: nickname);
    _set(player);
    return player;
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<PlayerProfile> signInAsGuest() async {
    const player = PlayerProfile(uid: 'fake-guest', nickname: 'Guest', isGuest: true);
    _set(player);
    return player;
  }

  @override
  Future<void> signOut() async => _set(null);
}
