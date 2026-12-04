import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A place to keep secrets. The app uses [SecureStorageSecretStore] (Android Keystore);
/// tests use an in-memory map.
abstract interface class SecretStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

/// [SecretStore] backed by `flutter_secure_storage`, which encrypts values with a
/// key kept in the Android Keystore.
class SecureStorageSecretStore implements SecretStore {
  const SecureStorageSecretStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
}

/// Creates the database encryption key once and returns the same key every time after.
///
/// The key is 32 random bytes from a cryptographically secure generator. It is never
/// hard-coded and never leaves secure storage except to open the database.
class DbKeyStore {
  DbKeyStore(this._store, {Random? random}) : _random = random ?? Random.secure();

  static const keyName = 'quiz_arena_db_key';
  static const keyLengthBytes = 32;

  final SecretStore _store;
  final Random _random;
  Future<String>? _key;

  /// The key. Parallel callers share one lookup, so two keys can never be created.
  Future<String> getOrCreateKey() => _key ??= _loadOrCreate();

  Future<String> _loadOrCreate() async {
    final existing = await _store.read(keyName);
    if (existing != null && existing.isNotEmpty) return existing;

    final bytes = List<int>.generate(keyLengthBytes, (_) => _random.nextInt(256));
    final key = base64UrlEncode(bytes);
    await _store.write(keyName, key);
    return key;
  }
}
