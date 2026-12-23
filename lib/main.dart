// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';
import 'core/services/supabase_account_repository.dart';
import 'core/services/auth_repository.dart';
import 'core/services/auth_session_state.dart';
import 'core/services/token_storage_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final tokenStorage = TokenStorageService(key: 'kostku_supabase_session_v1');
  final storage = AccountSessionStorage(tokenStorage);

  sb.SupabaseClient? client;
  final uri = Uri.tryParse(url);
  if (uri != null && uri.scheme == 'https' &&
      uri.host.endsWith('.supabase.co') && key.startsWith('sb_publishable_')) {
    await sb.Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: sb.FlutterAuthClientOptions(
        localStorage: storage,
        detectSessionInUri: false,
      ),
    );
    client = sb.Supabase.instance.client;
  }
  final repository = SupabaseAccountRepository(
    client: client,
    sessionStorage: storage,
  );
  final state = AuthSessionState(isAuthenticated: false);

  Get.put<TokenStorageService>(tokenStorage, permanent: true);
  Get.put<AuthRepository>(repository, permanent: true);
  Get.put<AuthSessionState>(state, permanent: true);

  client?.auth.onAuthStateChange.listen((event) {
    if (event.event == sb.AuthChangeEvent.signedOut && state.isAuthenticated && repository.profile != null) {
      repository.forgetProfile();
      state.markLoggedOut();
      Get.offAllNamed(AppRoutes.login);
    }
  }, onError: (Object _) {
    // A transient refresh failure must not crash the app.
  });

  runApp(const KostKuApp(initialRoute: AppRoutes.splash));
}

class KostKuApp extends StatelessWidget {
  final String initialRoute;

  const KostKuApp({super.key, this.initialRoute = AppRoutes.login});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'KostKu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: initialRoute,
      getPages: AppPages.pages,
    );
  }
}
