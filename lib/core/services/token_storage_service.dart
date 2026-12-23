import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStorage {
  Future<void> saveToken(String token);

  Future<String?> readToken();

  Future<void> deleteToken();

  Future<bool> hasToken();
}

class TokenStorageService implements TokenStorage {
  final String _tokenKey;

  final FlutterSecureStorage _storage;

  TokenStorageService({FlutterSecureStorage? storage, String key = 'kostku_auth_token'})
    : _tokenKey = key,
      _storage = storage ?? FlutterSecureStorage();

  @override
  Future<void> saveToken(String token) async {
    if (token.trim().isEmpty) {
      throw ArgumentError('Token tidak boleh kosong.');
    }

    await _storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<String?> readToken() async {
    return _storage.read(key: _tokenKey);
  }

  @override
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  @override
  Future<bool> hasToken() async {
    final token = await readToken();

    return token != null && token.trim().isNotEmpty;
  }
}
