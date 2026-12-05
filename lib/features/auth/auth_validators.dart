/// Checks for the sign-in and register forms. Owner: Part 1.
///
/// Each function returns an error message to show under the field, or `null` when
/// the value is fine, so it can be passed straight to `TextFormField.validator`.
abstract final class AuthValidators {
  static const nicknameMin = 3;
  static const nicknameMax = 15;

  /// Firebase Authentication refuses passwords shorter than 6 characters.
  static const passwordMin = 6;

  static final _nicknameChars = RegExp(r'^[A-Za-z0-9_]+$');

  // Simple on purpose: something@something.something. Firebase does the full check.
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// 3–15 characters: letters, digits and `_` only. Uniqueness is checked later,
  /// in Firestore, because only the server knows every nickname.
  static String? nickname(String? value) {
    final nickname = value?.trim() ?? '';
    if (nickname.isEmpty) return 'Enter a nickname';
    if (nickname.length < nicknameMin || nickname.length > nicknameMax) {
      return 'Nickname must be $nicknameMin–$nicknameMax characters';
    }
    if (!_nicknameChars.hasMatch(nickname)) {
      return 'Use only letters, digits and _';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email';
    if (!_email.hasMatch(email)) return 'Enter a valid email';
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter a password';
    if (password.length < passwordMin) {
      return 'Password must be at least $passwordMin characters';
    }
    return null;
  }

  /// For the "confirm password" field: must equal [password].
  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Confirm your password';
    if (value != password) return 'Passwords do not match';
    return null;
  }

  /// The form of a nickname used to compare them: "Ali", "ali" and " ALI " are the
  /// same nickname. Used as the Firestore document ID in `nicknames/`.
  static String nicknameKey(String nickname) => nickname.trim().toLowerCase();
}
