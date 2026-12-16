// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';
import 'core/services/auth_api_service.dart';
import 'core/services/auth_repository.dart';
import 'core/services/auth_session_state.dart';
import 'core/services/token_storage_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorageService();

  final hasToken = await tokenStorage.hasToken();

  final apiService = AuthApiService();

  final repository = AuthRepository(
    apiService: apiService,
    tokenStorage: tokenStorage,
  );

  Get.put<TokenStorageService>(tokenStorage, permanent: true);

  Get.put<AuthApiService>(apiService, permanent: true);

  Get.put<AuthRepository>(repository, permanent: true);

  Get.put<AuthSessionState>(
    AuthSessionState(isAuthenticated: hasToken),
    permanent: true,
  );

  runApp(KostKuApp(initialRoute: hasToken ? AppRoutes.home : AppRoutes.login));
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
