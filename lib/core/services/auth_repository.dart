import 'auth_api_service.dart';
import 'token_storage_service.dart';

class AuthRepository {
  final AuthApiService apiService;
  final TokenStorage tokenStorage;

  AuthRepository({required this.apiService, required this.tokenStorage});

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = await apiService.login(email: email, password: password);

    await tokenStorage.saveToken(session.token);

    return session;
  }

  Future<AuthSession> register({
    required String email,
    required String password,
  }) async {
    final session = await apiService.register(email: email, password: password);

    await tokenStorage.saveToken(session.token);

    return session;
  }

  Future<bool> isAuthenticated() {
    return tokenStorage.hasToken();
  }

  Future<void> logout() {
    return tokenStorage.deleteToken();
  }
}
