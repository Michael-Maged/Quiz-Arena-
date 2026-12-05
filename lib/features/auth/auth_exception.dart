import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;

/// The app's own sign-in error, with a message the player can read.
///
/// The repository turns every Firebase error into one of these, so views and
/// view-models never deal with Firebase error codes.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  static const nicknameTaken = AuthException('This nickname is taken');
  static const noInternet =
      AuthException('No internet connection. Check it and try again');

  /// Turns a Firebase Authentication or Firestore error into a clear message.
  factory AuthException.from(Object error) {
    if (error is AuthException) return error;
    if (error is FirebaseAuthException) return _fromAuthCode(error.code);
    if (error is FirebaseException && error.code == 'unavailable') return noInternet;
    return const AuthException('Something went wrong. Try again');
  }

  static AuthException _fromAuthCode(String code) => switch (code) {
        // Newer Firebase versions answer "invalid-credential" for both a wrong
        // email and a wrong password, so the message doesn't say which.
        'wrong-password' || 'user-not-found' || 'invalid-credential' =>
          const AuthException('Wrong email or password'),
        'invalid-email' => const AuthException('Enter a valid email'),
        'email-already-in-use' =>
          const AuthException('An account with this email already exists'),
        'weak-password' =>
          const AuthException('Password is too weak. Use at least 6 characters'),
        'user-disabled' => const AuthException('This account has been disabled'),
        'too-many-requests' =>
          const AuthException('Too many attempts. Wait a moment and try again'),
        'network-request-failed' => noInternet,
        'operation-not-allowed' =>
          const AuthException('This sign-in method is not enabled'),
        _ => const AuthException('Something went wrong. Try again'),
      };

  @override
  String toString() => 'AuthException: $message';
}
