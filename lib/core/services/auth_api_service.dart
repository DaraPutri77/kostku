import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthSession {
  final String token;
  final String? userId;

  const AuthSession({required this.token, this.userId});
}

class AuthApiException implements Exception {
  final String message;
  final int statusCode;

  const AuthApiException({required this.message, required this.statusCode});

  @override
  String toString() => message;
}

class AuthApiService {
  final http.Client _client;
  final Uri _baseUri;
  final String _apiKey;

  AuthApiService({
    http.Client? client,
    String? apiKey,
    String baseUrl = 'https://reqres.in',
  }) : _client = client ?? http.Client(),
       _apiKey = (apiKey ?? const String.fromEnvironment('REQRES_API_KEY'))
           .trim(),
       _baseUri = Uri.parse(baseUrl);

  Future<AuthSession> login({required String email, required String password}) {
    return _authenticate(
      endpoint: '/api/login',
      email: email,
      password: password,
    );
  }

  Future<AuthSession> register({
    required String email,
    required String password,
  }) {
    return _authenticate(
      endpoint: '/api/register',
      email: email,
      password: password,
    );
  }

  Future<AuthSession> _authenticate({
    required String endpoint,
    required String email,
    required String password,
  }) async {
    if (_apiKey.isEmpty) {
      throw const AuthApiException(
        message: 'ReqRes API key belum dikonfigurasi.',
        statusCode: 0,
      );
    }

    if (email.trim().isEmpty || password.isEmpty) {
      throw ArgumentError('Email dan password wajib diisi.');
    }

    try {
      final response = await _client
          .post(
            _baseUri.resolve(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'x-api-key': _apiKey,
            },
            body: jsonEncode({'email': email.trim(), 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is! Map) {
        throw AuthApiException(
          message: 'Format respons server tidak valid.',
          statusCode: response.statusCode,
        );
      }

      final data = Map<String, dynamic>.from(decoded);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthApiException(
          message: (data['error'] ?? data['message'] ?? 'Autentikasi gagal.')
              .toString(),
          statusCode: response.statusCode,
        );
      }

      final token = data['token'];

      if (token is! String || token.trim().isEmpty) {
        throw AuthApiException(
          message: 'Server tidak memberikan token autentikasi.',
          statusCode: response.statusCode,
        );
      }

      return AuthSession(token: token.trim(), userId: data['id']?.toString());
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException(
        message: 'Koneksi ke server timeout.',
        statusCode: 0,
      );
    } on http.ClientException {
      throw const AuthApiException(
        message: 'Tidak dapat terhubung ke server.',
        statusCode: 0,
      );
    } on FormatException {
      throw const AuthApiException(
        message: 'Respons server tidak dapat dibaca.',
        statusCode: 0,
      );
    }
  }

  void close() {
    _client.close();
  }
}
