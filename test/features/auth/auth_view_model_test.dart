import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/features/auth/auth_exception.dart';
import 'package:quiz_arena/features/auth/view_models/auth_view_model.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const _ali = PlayerProfile(uid: 'u1', nickname: 'Ali');

void main() {
  late _MockAuthRepository repository;
  late AuthViewModel vm;

  setUp(() {
    repository = _MockAuthRepository();
    vm = AuthViewModel(repository: repository);
  });

  group('signIn', () {
    test('goes loading → success', () async {
      final done = Completer<PlayerProfile>();
      when(() => repository.signIn(email: 'a@b.co', password: 'secret1'))
          .thenAnswer((_) => done.future);

      final result = vm.signIn(email: 'a@b.co', password: 'secret1');
      expect(vm.isLoading, isTrue);

      done.complete(_ali);
      expect(await result, isTrue);
      expect(vm.isLoading, isFalse);
      expect(vm.error, isNull);
    });

    test('a wrong password shows its message', () async {
      when(() => repository.signIn(email: any(named: 'email'), password: any(named: 'password')))
          .thenThrow(const AuthException('Wrong email or password'));

      expect(await vm.signIn(email: 'a@b.co', password: 'nope00'), isFalse);
      expect(vm.error, 'Wrong email or password');
      expect(vm.isLoading, isFalse);
    });

    test('an unexpected error shows a general message', () async {
      when(() => repository.signIn(email: any(named: 'email'), password: any(named: 'password')))
          .thenThrow(StateError('boom'));

      await vm.signIn(email: 'a@b.co', password: 'secret1');
      expect(vm.error, 'Something went wrong. Try again');
    });

    test('a second tap while loading is ignored', () async {
      final done = Completer<PlayerProfile>();
      when(() => repository.signIn(email: any(named: 'email'), password: any(named: 'password')))
          .thenAnswer((_) => done.future);

      final first = vm.signIn(email: 'a@b.co', password: 'secret1');
      expect(await vm.signIn(email: 'a@b.co', password: 'secret1'), isFalse);
      done.complete(_ali);
      await first;

      verify(() => repository.signIn(email: 'a@b.co', password: 'secret1')).called(1);
    });
  });

  test('register passes the nickname on', () async {
    when(() => repository.register(email: 'a@b.co', password: 'secret1', nickname: 'Ali'))
        .thenAnswer((_) async => _ali);

    expect(await vm.register(email: 'a@b.co', password: 'secret1', nickname: 'Ali'), isTrue);
  });

  test('a new action clears the old error', () async {
    when(() => repository.signInAsGuest()).thenThrow(AuthException.noInternet);
    await vm.signInAsGuest();
    expect(vm.error, isNotNull);

    when(() => repository.sendPasswordReset(any())).thenAnswer((_) async {});
    expect(await vm.sendPasswordReset('a@b.co'), isTrue);
    expect(vm.error, isNull);
  });

  test('clearError removes the error and notifies', () async {
    when(() => repository.signInAsGuest()).thenThrow(AuthException.noInternet);
    await vm.signInAsGuest();
    var notified = 0;
    vm.addListener(() => notified++);

    vm.clearError();

    expect(vm.error, isNull);
    expect(notified, 1);
  });

  group('restoreSession', () {
    test('true when a player is signed in', () async {
      when(() => repository.authChanges()).thenAnswer((_) => Stream.value(_ali));
      expect(await vm.restoreSession(), isTrue);
    });

    test('false when nobody is signed in', () async {
      when(() => repository.authChanges()).thenAnswer((_) => Stream.value(null));
      expect(await vm.restoreSession(), isFalse);
    });

    test('false when there is no answer in time', () async {
      final silent = StreamController<PlayerProfile?>();
      addTearDown(silent.close);
      when(() => repository.authChanges()).thenAnswer((_) => silent.stream);
      final quick = AuthViewModel(
        repository: repository,
        sessionTimeout: const Duration(milliseconds: 10),
      );

      expect(await quick.restoreSession(), isFalse);
    });
  });
}
