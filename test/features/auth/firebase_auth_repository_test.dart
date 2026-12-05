import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/auth/auth_exception.dart';
import 'package:quiz_arena/features/auth/data_sources/players_store.dart';
import 'package:quiz_arena/features/auth/data_sources/players_tables.dart';
import 'package:quiz_arena/features/auth/repositories/firebase_auth_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockCredential extends Mock implements UserCredential {}

_MockUser _user(String uid, {bool anonymous = false, String? displayName, String? email}) {
  final user = _MockUser();
  when(() => user.uid).thenReturn(uid);
  when(() => user.isAnonymous).thenReturn(anonymous);
  when(() => user.displayName).thenReturn(displayName);
  when(() => user.email).thenReturn(email);
  when(() => user.delete()).thenAnswer((_) async {});
  when(() => user.updateDisplayName(any())).thenAnswer((_) async {});
  return user;
}

_MockCredential _credential(User user) {
  final credential = _MockCredential();
  when(() => credential.user).thenReturn(user);
  return credential;
}

void main() {
  setUpAll(sqfliteFfiInit);

  late _MockAuth auth;
  late StreamController<User?> authEvents;
  late FakeFirebaseFirestore firestore;
  late AppDatabase database;
  late PlayersStore players;
  late FirebaseAuthRepository repository;

  setUp(() {
    auth = _MockAuth();
    authEvents = StreamController<User?>.broadcast();
    when(() => auth.authStateChanges()).thenAnswer((_) => authEvents.stream);
    firestore = FakeFirebaseFirestore();
    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(playersTables);
    players = PlayersStore(database);
    repository = FirebaseAuthRepository(auth: auth, firestore: firestore, players: players);
  });

  tearDown(() async {
    await repository.dispose();
    await authEvents.close();
    await database.close();
  });

  void registerAs(User user) {
    when(() => auth.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        )).thenAnswer((_) async => _credential(user));
  }

  group('register', () {
    test('creates the player, reserves the nickname and signs them in', () async {
      registerAs(_user('u1'));

      final player = await repository.register(
        email: 'ali@example.com',
        password: 'secret1',
        nickname: 'Ali',
      );

      expect(player.nickname, 'Ali');
      expect(repository.currentPlayer?.uid, 'u1');
      expect((await firestore.doc('nicknames/ali').get()).data(), {'uid': 'u1'});
      final doc = (await firestore.doc('players/u1').get()).data()!;
      expect(doc['nickname'], 'Ali');
      expect(doc['nicknameLower'], 'ali');
      expect((await players.find('u1'))?.nickname, 'Ali');
    });

    test('a taken nickname (any case) fails and removes the new account', () async {
      await firestore.doc('nicknames/ali').set({'uid': 'someone-else'});
      final user = _user('u2');
      registerAs(user);

      await expectLater(
        repository.register(email: 'b@example.com', password: 'secret1', nickname: 'ALI'),
        throwsA(isA<AuthException>()
            .having((e) => e.message, 'message', 'This nickname is taken')),
      );

      verify(() => user.delete()).called(1);
      expect(repository.currentPlayer, isNull);
      expect((await firestore.doc('players/u2').get()).exists, isFalse);
    });

    test('an email already in use gives a clear message', () async {
      when(() => auth.createUserWithEmailAndPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenThrow(FirebaseAuthException(code: 'email-already-in-use'));

      await expectLater(
        repository.register(email: 'a@example.com', password: 'secret1', nickname: 'Ali'),
        throwsA(isA<AuthException>().having(
            (e) => e.message, 'message', 'An account with this email already exists')),
      );
    });
  });

  group('sign in', () {
    test('loads the nickname from Firestore the first time', () async {
      await firestore.doc('players/u1').set({'nickname': 'Ali'});
      when(() => auth.signInWithEmailAndPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenAnswer((_) async => _credential(_user('u1')));

      final player = await repository.signIn(email: 'ali@example.com', password: 'secret1');

      expect(player.nickname, 'Ali');
      expect((await players.find('u1'))?.nickname, 'Ali'); // now saved for offline use
    });

    test('a wrong password gives "Wrong email or password"', () async {
      when(() => auth.signInWithEmailAndPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenThrow(FirebaseAuthException(code: 'invalid-credential'));

      await expectLater(
        repository.signIn(email: 'ali@example.com', password: 'nope00'),
        throwsA(isA<AuthException>()
            .having((e) => e.message, 'message', 'Wrong email or password')),
      );
      expect(repository.currentPlayer, isNull);
    });

    test('guests get a generated nickname and the guest flag', () async {
      when(() => auth.signInAnonymously())
          .thenAnswer((_) async => _credential(_user('k3f9xyz', anonymous: true)));

      final guest = await repository.signInAsGuest();

      expect(guest.isGuest, isTrue);
      expect(guest.nickname, 'Guest_k3f9');
    });
  });

  group('auth changes', () {
    test('a restored session is reported with the saved nickname', () async {
      await players.save(const PlayerProfile(uid: 'u1', nickname: 'Ali'));
      final next = repository.authChanges().first;

      authEvents.add(_user('u1'));

      expect((await next)?.nickname, 'Ali');
      expect(repository.currentPlayer?.nickname, 'Ali');
    });

    test('signing out reports null', () async {
      when(() => auth.signOut()).thenAnswer((_) async => authEvents.add(null));
      final next = repository.authChanges().first;

      await repository.signOut();

      expect(await next, isNull);
      expect(repository.currentPlayer, isNull);
    });

    test('a new listener gets the current player straight away', () async {
      authEvents.add(null);
      await pumpEventQueue();

      expect(await repository.authChanges().first, isNull);
    });
  });

  group('AuthException.from', () {
    test('maps Firebase codes to clear messages', () {
      String message(String code) =>
          AuthException.from(FirebaseAuthException(code: code)).message;

      expect(message('wrong-password'), 'Wrong email or password');
      expect(message('user-not-found'), 'Wrong email or password');
      expect(message('network-request-failed'), startsWith('No internet'));
      expect(message('too-many-requests'), startsWith('Too many attempts'));
      expect(message('something-new'), 'Something went wrong. Try again');
    });
  });
}
