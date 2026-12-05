import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/contracts/contracts.dart';
import '../auth_exception.dart';
import '../auth_validators.dart';
import '../data_sources/players_store.dart';

/// Sign-in with Firebase Authentication, and the player's profile in Firestore
/// and the local `players` table. Owner: Part 1.
///
/// Firestore documents:
/// ```
/// players/{uid}             { nickname, nicknameLower, avatar, createdAt }
/// nicknames/{nicknameLower} { uid }   ← one document per nickname makes them unique
/// ```
/// Every method throws [AuthException] with a readable message when it fails.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required this._auth,
    required this._firestore,
    required this._players,
  }) {
    // Firebase keeps the user signed in between launches and reports them here
    // shortly after start-up, so the splash screen just waits for the first event.
    _subscription = _auth.authStateChanges().listen(_onUserChanged);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final PlayersStore _players;
  late final StreamSubscription<User?> _subscription;
  final _changes = StreamController<PlayerProfile?>.broadcast();

  PlayerProfile? _current;

  /// `true` once the signed-in player (or nobody) is known.
  bool _ready = false;

  /// `true` while register or sign-in run: they set the player themselves, so the
  /// auth event they cause is ignored (it would come before the profile exists).
  bool _busy = false;

  /// Counts auth events, so an older event that finishes loading late is dropped.
  int _event = 0;

  CollectionReference<Map<String, dynamic>> get _playerDocs =>
      _firestore.collection('players');

  CollectionReference<Map<String, dynamic>> get _nicknameDocs =>
      _firestore.collection('nicknames');

  /// Guests get a generated nickname, for example `Guest_k3f9`.
  static String guestNickname(String uid) =>
      'Guest_${uid.substring(0, uid.length < 4 ? uid.length : 4)}';

  @override
  PlayerProfile? get currentPlayer => _current;

  /// Emits the current player as soon as it is known, then every change.
  @override
  Stream<PlayerProfile?> authChanges() {
    StreamSubscription<PlayerProfile?>? inner;
    late final StreamController<PlayerProfile?> controller;
    controller = StreamController<PlayerProfile?>(
      onListen: () {
        // Listen first, then add the current value, so no change is missed in between.
        inner = _changes.stream.listen(controller.add);
        if (_ready) controller.add(_current);
      },
      onCancel: () => inner?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<PlayerProfile> register({
    required String email,
    required String password,
    required String nickname,
  }) =>
      _exclusive(() async {
        final cleanNickname = nickname.trim();
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user!;
        try {
          await _claimNickname(user.uid, cleanNickname);
        } catch (_) {
          // Nickname taken (or no internet): remove the account just created, so
          // the player can try again with the same email.
          try {
            await user.delete();
          } catch (_) {
            // Keep the original error: it is the one the player needs to see.
          }
          rethrow;
        }
        // Kept by Firebase on the device: a fallback name when offline.
        await user.updateDisplayName(cleanNickname);
        return PlayerProfile(uid: user.uid, nickname: cleanNickname);
      });

  /// Reserves the nickname and creates the player document in **one** transaction.
  ///
  /// A "does it exist?" query is not enough: two players could register the same
  /// nickname at the same moment. Inside a transaction Firestore retries if
  /// `nicknames/{key}` changes between our read and our write, so only one wins.
  Future<void> _claimNickname(String uid, String nickname) async {
    final key = AuthValidators.nicknameKey(nickname);
    var taken = false;
    await _firestore.runTransaction((tx) async {
      final reserved = await tx.get(_nicknameDocs.doc(key));
      if (reserved.exists && reserved.data()?['uid'] != uid) {
        taken = true;
        return;
      }
      tx.set(_nicknameDocs.doc(key), {'uid': uid});
      tx.set(_playerDocs.doc(uid), {
        'nickname': nickname,
        'nicknameLower': key,
        'avatar': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    if (taken) throw AuthException.nicknameTaken;
  }

  @override
  Future<PlayerProfile> signIn({required String email, required String password}) =>
      _exclusive(() async {
        final credential = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        return _profileFor(credential.user!);
      });

  @override
  Future<PlayerProfile> signInAsGuest() => _exclusive(() async {
        final credential = await _auth.signInAnonymously();
        return _profileFor(credential.user!);
      });

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw AuthException.from(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw AuthException.from(e);
    }
  }

  /// Runs register or sign-in: ignores the auth events they cause, saves the
  /// player locally, makes them the current player and maps errors.
  Future<PlayerProfile> _exclusive(Future<PlayerProfile> Function() action) async {
    _busy = true;
    try {
      final player = await action();
      await _players.save(player);
      _event++; // anything still loading from an older event is now out of date
      _set(player);
      return player;
    } catch (e) {
      throw AuthException.from(e);
    } finally {
      _busy = false;
    }
  }

  Future<void> _onUserChanged(User? user) async {
    final event = ++_event;
    if (_busy) return;
    PlayerProfile? player;
    try {
      player = user == null ? null : await _profileFor(user);
    } catch (_) {
      player = user == null ? null : _fallbackProfile(user);
    }
    if (_busy || event != _event) return;
    _set(player);
  }

  /// The profile of a signed-in [user]: from this device first (works offline),
  /// otherwise from Firestore, otherwise a fallback.
  Future<PlayerProfile> _profileFor(User user) async {
    if (user.isAnonymous) {
      final guest = PlayerProfile(
        uid: user.uid,
        nickname: guestNickname(user.uid),
        isGuest: true,
      );
      await _players.save(guest);
      return guest;
    }

    final local = await _players.find(user.uid);
    if (local != null) return local;

    try {
      final doc = await _playerDocs.doc(user.uid).get();
      final nickname = doc.data()?['nickname'] as String?;
      if (nickname != null) {
        final player = PlayerProfile(uid: user.uid, nickname: nickname);
        await _players.save(player);
        return player;
      }
    } on FirebaseException {
      // Offline and never seen on this device: use the fallback below.
    }
    return _fallbackProfile(user);
  }

  PlayerProfile _fallbackProfile(User user) => PlayerProfile(
        uid: user.uid,
        nickname: user.displayName ?? user.email?.split('@').first ?? 'Player',
        isGuest: user.isAnonymous,
      );

  void _set(PlayerProfile? player) {
    _current = player;
    _ready = true;
    _changes.add(player);
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
