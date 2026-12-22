import 'auth_api_service.dart';
import 'token_storage_service.dart';

class AuthRepository {
  final AuthApiService apiService;
  final TokenStorage tokenStorage;
  String? _sessionToken;

  AuthRepository({required this.apiService, required this.tokenStorage});

  Future<AuthSession> login({
    required String email,
    required String password,
    bool persistSession = true,
  }) async {
    final session = await apiService.login(email: email, password: password);

    if (persistSession) {
      await tokenStorage.saveToken(session.token);
    } else {
      await tokenStorage.deleteToken();
    }
    _sessionToken = session.token;

    return session;
  }

  Future<AuthSession> register({
    required String email,
    required String password,
  }) async {
    final session = await apiService.register(email: email, password: password);

    await tokenStorage.saveToken(session.token);
    _sessionToken = session.token;

    return session;
  }

  Future<bool> isAuthenticated() async {
    return _sessionToken != null || await tokenStorage.hasToken();
  }

  Future<void> logout() async {
    await tokenStorage.deleteToken();
    _sessionToken = null;
  }
}
