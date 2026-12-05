import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/auth/auth_validators.dart';

void main() {
  group('nickname', () {
    test('2 characters is too short', () {
      expect(AuthValidators.nickname('Al'), isNotNull);
    });

    test('3 characters is fine', () {
      expect(AuthValidators.nickname('Ali'), isNull);
    });

    test('15 characters is fine', () {
      expect(AuthValidators.nickname('a' * 15), isNull);
    });

    test('16 characters is too long', () {
      expect(AuthValidators.nickname('a' * 16), isNotNull);
    });

    test('spaces and symbols are refused', () {
      expect(AuthValidators.nickname('Ali Baba'), isNotNull);
      expect(AuthValidators.nickname('ali!'), isNotNull);
      expect(AuthValidators.nickname('ali-b'), isNotNull);
    });

    test('letters, digits and _ are allowed', () {
      expect(AuthValidators.nickname('Quiz_King99'), isNull);
    });

    test('empty or null asks for a nickname', () {
      expect(AuthValidators.nickname(''), 'Enter a nickname');
      expect(AuthValidators.nickname(null), 'Enter a nickname');
    });

    test('surrounding spaces are ignored', () {
      expect(AuthValidators.nickname('  Ali  '), isNull);
    });
  });

  group('nicknameKey', () {
    test('compares nicknames without case and outer spaces', () {
      expect(AuthValidators.nicknameKey(' Ali '), 'ali');
      expect(AuthValidators.nicknameKey('ALI'), AuthValidators.nicknameKey('ali'));
    });
  });

  group('email', () {
    test('accepts a normal address', () {
      expect(AuthValidators.email('player@example.com'), isNull);
    });

    test('refuses empty and malformed addresses', () {
      expect(AuthValidators.email(''), 'Enter your email');
      expect(AuthValidators.email('player'), isNotNull);
      expect(AuthValidators.email('player@example'), isNotNull);
      expect(AuthValidators.email('pla yer@example.com'), isNotNull);
    });
  });

  group('password', () {
    test('needs at least 6 characters', () {
      expect(AuthValidators.password(''), 'Enter a password');
      expect(AuthValidators.password('12345'), isNotNull);
      expect(AuthValidators.password('123456'), isNull);
    });

    test('confirmation must match', () {
      expect(AuthValidators.confirmPassword('secret1', 'secret1'), isNull);
      expect(AuthValidators.confirmPassword('secret2', 'secret1'), 'Passwords do not match');
      expect(AuthValidators.confirmPassword('', 'secret1'), 'Confirm your password');
    });
  });
}
