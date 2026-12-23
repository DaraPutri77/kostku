import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_api_service.dart';
import 'auth_repository.dart';
import 'token_storage_service.dart';

enum AccountRole {
  tenant('Penyewa Kost'),
  owner('Pemilik Kost'),
  admin('Administrator');

  const AccountRole(this.label);

  final String label;
}

class AccountProfile {
  const AccountProfile({
    required this.id,
    required this.fullName,
    required this.role,
  });

  final String id;
  final String fullName;
  final AccountRole role;

  factory AccountProfile.fromRow(Map<String, dynamic> row) {
    final id = row['id'];
    final name = row['full_name'];
    final role = row['role'];

    if (id is! String || id.isEmpty || name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid account profile');
    }

    return AccountProfile(
      id: id,
      fullName: name,
      role: AccountRole.values.byName(role is String ? role : ''),
    );
  }
}

/// Separate secure session key from the historical ReqRes token.
/// The SDK manages token refresh; passwords are never stored here.
class AccountSessionStorage extends sb.LocalStorage {
  AccountSessionStorage(this.storage);

  final TokenStorage storage;

  bool remember = true;

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() => storage.readToken();

  @override
  Future<bool> hasAccessToken() => storage.hasToken();

  @override
  Future<void> persistSession(String persistSessionString) async {
    if (remember) {
      await storage.saveToken(persistSessionString);
    }
  }

  @override
  Future<void> removePersistedSession() => storage.deleteToken();

  Future<void> setRemember(bool value) async {
    remember = value;
    await storage.deleteToken();
  }
}

/// The legacy repository remains available for existing isolated tests only.
/// Production uses this implementation, never ReqRes or client-selected roles.
class SupabaseAccountRepository extends AuthRepository {
  SupabaseAccountRepository({
    required this._client,
    required this.sessionStorage,
  }) : super(
         apiService: AuthApiService(),
         tokenStorage: sessionStorage.storage,
       );

  final sb.SupabaseClient? _client;
  final AccountSessionStorage sessionStorage;

  AccountProfile? _profile;

  AccountProfile? get profile => _profile;

  sb.SupabaseClient get _configured =>
      _client ??
      (throw const AuthApiException(
        message: 'Supabase belum dikonfigurasi. Jalankan aplikasi dengan URL dan publishable key.',
        statusCode: 0,
      ));

  Future<AccountProfile> _readProfile(String id) async {
    final row = await _configured
        .from('kostku_profiles')
        .select('id,full_name,role')
        .eq('id', id)
        .single();

    final profile = AccountProfile.fromRow(row);

    if (profile.id != id) {
      throw const FormatException('Profile identity mismatch');
    }

    return profile;
  }

  AuthApiException _error(sb.AuthException error) {
    final message = switch (error.code) {
      'invalid_credentials' => 'Email atau kata sandi salah.',

      'email_not_confirmed' => 'Email belum dikonfirmasi. Periksa kotak masuk.',

      'user_already_exists' ||
      'email_exists' => 'Email telah terdaftar. Silakan masuk.',

      'weak_password' => 'Kata sandi belum memenuhi ketentuan keamanan.',

      'email_address_not_authorized' =>
        'Layanan email proyek belum mengizinkan alamat ini.',

      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Batas permintaan tercapai. Coba lagi nanti.',

      _ => 'Autentikasi gagal. Periksa koneksi, konfigurasi, atau status akun.',
    };

    return AuthApiException(
      message: message,
      statusCode: int.tryParse(error.statusCode ?? '') ?? 0,
    );
  }

  Future<void> _discardSession() async {
    _profile = null;

    await sessionStorage.setRemember(false);

    if (_client?.auth.currentSession != null) {
      await _client!.auth.signOut(scope: sb.SignOutScope.local);
    }
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    bool persistSession = true,
  }) async {
    final client = _configured;

    await _discardSession();
    await sessionStorage.setRemember(persistSession);

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final session = response.session;
      final user = response.user;

      if (session == null || user == null) {
        throw const AuthApiException(
          message: 'Sesi akun tidak tersedia.',
          statusCode: 401,
        );
      }

      _profile = await _readProfile(user.id);

      return AuthSession(token: session.accessToken, userId: user.id);
    } catch (error) {
      try {
        await _discardSession();
      } catch (_) {
        // Never grant access if profile validation fails.
      }

      if (error is sb.AuthException) {
        throw _error(error);
      }

      if (error is AuthApiException) {
        rethrow;
      }

      throw const AuthApiException(
        message:
            'Profil akun tidak dapat dibaca. Periksa migration dan koneksi.',
        statusCode: 0,
      );
    }
  }

  /// Returns true if login still requires email confirmation.
  Future<bool> registerAccount({
    required String fullName,
    required String email,
    required String password,
    required AccountRole role,
  }) async {
    if (role == AccountRole.admin) {
      throw const AuthApiException(
        message: 'Admin hanya dapat ditetapkan oleh pengelola sistem.',
        statusCode: 403,
      );
    }

    final client = _configured;

    await _discardSession();

    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim(), 'role': role.name},
      );

      final confirmationNeeded = response.session == null;

      // Register always returns to the sign-in screen,
      // not an assumed role.
      if (!confirmationNeeded) {
        await _discardSession();
      }

      return confirmationNeeded;
    } on sb.AuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
  }) {
    throw const AuthApiException(
      message: 'Pendaftaran memerlukan nama dan peran.',
      statusCode: 400,
    );
  }

  @override
  Future<bool> isAuthenticated() async {
    _profile = null;

    final client = _client;

    if (client == null) {
      return false;
    }

    var session = client.auth.currentSession;

    if (session == null) {
      return false;
    }

    try {
      if (session.isExpired) {
        session = (await client.auth.refreshSession()).session;

        if (session == null) {
          return false;
        }
      }

      final user = (await client.auth.getUser()).user;

      if (user == null) {
        return false;
      }

      _profile = await _readProfile(user.id);

      return true;
    } on sb.AuthException catch (error) {
      if (error.statusCode == '401' ||
          error.statusCode == '403' ||
          error.code == 'refresh_token_not_found' ||
          error.code == 'refresh_token_already_used') {
        await _discardSession();

        return false;
      }

      rethrow;
    }
  }

  Future<List<AccountProfile>> listProfiles() async {
    if (_profile?.role != AccountRole.admin) {
      throw StateError('Admin access required');
    }

    // The RLS policy is the authorization boundary on the server.
    final rows = await _configured
        .from('kostku_profiles')
        .select('id,full_name,role')
        .order('full_name');

    return rows.map(AccountProfile.fromRow).toList();
  }

  @override
  Future<void> logout() => _discardSession();

  void forgetProfile() {
    _profile = null;
  }
}
