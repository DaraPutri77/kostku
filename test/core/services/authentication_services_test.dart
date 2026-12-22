import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kostku/core/services/auth_api_service.dart';
import 'package:kostku/core/services/auth_repository.dart';
import 'package:kostku/core/services/token_storage_service.dart';

class FakeTokenStorage implements TokenStorage {
  String? token;

  @override
  Future<void> saveToken(String value) async {
    token = value;
  }

  @override
  Future<String?> readToken() async {
    return token;
  }

  @override
  Future<void> deleteToken() async {
    token = null;
  }

  @override
  Future<bool> hasToken() async {
    return token != null && token!.isNotEmpty;
  }
}

void main() {
  group('AuthApiService', () {
    test('Login berhasil mengembalikan token', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/login');
        expect(request.headers['x-api-key'], 'test-key');

        final body = jsonDecode(request.body) as Map<String, dynamic>;

        expect(body['email'], 'test@example.com');
        expect(body['password'], 'password123');

        return http.Response(
          jsonEncode({'token': 'login-token'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = AuthApiService(client: client, apiKey: 'test-key');

      addTearDown(api.close);

      final result = await api.login(
        email: 'test@example.com',
        password: 'password123',
      );

      expect(result.token, 'login-token');
    });

    test('Register berhasil mengembalikan token', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/register');

        return http.Response(
          jsonEncode({'id': 4, 'token': 'register-token'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = AuthApiService(client: client, apiKey: 'test-key');

      addTearDown(api.close);

      final result = await api.register(
        email: 'test@example.com',
        password: 'password123',
      );

      expect(result.token, 'register-token');
      expect(result.userId, '4');
    });

    test('Login gagal menghasilkan AuthApiException', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'user not found'}),
          400,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = AuthApiService(client: client, apiKey: 'test-key');

      addTearDown(api.close);

      expect(
        () => api.login(email: 'wrong@example.com', password: 'wrong-password'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.statusCode,
            'statusCode',
            400,
          ),
        ),
      );
    });

    test('API key kosong ditolak', () async {
      final api = AuthApiService(
        client: MockClient((request) async {
          fail('Request tidak boleh dikirim.');
        }),
        apiKey: '',
      );

      addTearDown(api.close);

      expect(
        () => api.login(email: 'test@example.com', password: 'password123'),
        throwsA(isA<AuthApiException>()),
      );
    });
  });

  group('AuthRepository', () {
    test('Login tanpa ingat saya hanya menyimpan sesi di memori', () async {
      final api = AuthApiService(
        client: MockClient((_) async => http.Response(
          jsonEncode({'token': 'temporary-token'}), 200,
        )),
        apiKey: 'test-key',
      );
      addTearDown(api.close);
      final storage = FakeTokenStorage()..token = 'old-token';
      final repository = AuthRepository(apiService: api, tokenStorage: storage);
      await repository.login(
        email: 'test@example.com', password: 'password123', persistSession: false,
      );
      expect(storage.token, isNull);
      expect(await repository.isAuthenticated(), isTrue);
      final restarted = AuthRepository(apiService: api, tokenStorage: storage);
      expect(await restarted.isAuthenticated(), isFalse);
      await repository.logout();
      expect(await repository.isAuthenticated(), isFalse);
    });

    test('Login menyimpan token dan logout menghapusnya', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'token': 'secure-token'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = AuthApiService(client: client, apiKey: 'test-key');

      addTearDown(api.close);

      final storage = FakeTokenStorage();

      final repository = AuthRepository(apiService: api, tokenStorage: storage);

      await repository.login(
        email: 'test@example.com',
        password: 'password123',
      );

      expect(storage.token, 'secure-token');
      expect(await repository.isAuthenticated(), isTrue);

      await repository.logout();

      expect(storage.token, isNull);
      expect(await repository.isAuthenticated(), isFalse);
    });
  });
}
