// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:kostku/app/middleware/auth_middleware.dart';
import 'package:kostku/app/routes/app_routes.dart';
import 'package:kostku/core/services/auth_api_service.dart';
import 'package:kostku/core/services/auth_repository.dart';
import 'package:kostku/core/services/auth_session_state.dart';
import 'package:kostku/core/services/token_storage_service.dart';
import 'package:kostku/modules/home/home_controller.dart';
import 'package:kostku/modules/home/home_view.dart';

class MemoryTokenStorage implements TokenStorage {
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
  late MemoryTokenStorage storage;
  late AuthApiService apiService;

  setUp(() {
    Get.reset();

    storage = MemoryTokenStorage();
    apiService = AuthApiService(apiKey: 'test-api-key');

    Get.put<AuthRepository>(
      AuthRepository(apiService: apiService, tokenStorage: storage),
      permanent: true,
    );

    Get.put<AuthSessionState>(
      AuthSessionState(isAuthenticated: false),
      permanent: true,
    );
  });

  tearDown(() {
    apiService.close();
    Get.reset();
  });

  testWidgets('Pengguna tanpa login tidak dapat membuka Home', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage(
            name: AppRoutes.login,
            page: () => const Scaffold(body: Center(child: Text('LOGIN PAGE'))),
          ),
          GetPage(
            name: AppRoutes.home,
            page: () => const Scaffold(body: Center(child: Text('HOME PAGE'))),
            middlewares: [AuthMiddleware()],
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('LOGIN PAGE'), findsOneWidget);
    expect(find.text('HOME PAGE'), findsNothing);
  });

  testWidgets('Pengguna yang sudah login dapat membuka Home', (tester) async {
    Get.find<AuthSessionState>().markAuthenticated();

    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage(
            name: AppRoutes.login,
            page: () => const Scaffold(body: Text('LOGIN PAGE')),
          ),
          GetPage(
            name: AppRoutes.home,
            page: () => const Scaffold(body: Text('HOME PAGE')),
            middlewares: [AuthMiddleware()],
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('HOME PAGE'), findsOneWidget);
    expect(find.text('LOGIN PAGE'), findsNothing);
  });

  testWidgets('Logout menghapus token dan kembali ke Login', (tester) async {
    storage.token = 'demo-token';

    Get.find<AuthSessionState>().markAuthenticated();

    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage(
            name: AppRoutes.login,
            page: () => const Scaffold(body: Center(child: Text('LOGIN PAGE'))),
          ),
          GetPage(
            name: AppRoutes.home,
            page: () => const HomeView(),
            binding: BindingsBuilder(() {
              Get.lazyPut<HomeController>(() => HomeController());
            }),
            middlewares: [AuthMiddleware()],
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang di KostKu'), findsOneWidget);
    expect(storage.token, 'demo-token');

    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    expect(storage.token, isNull);

    expect(Get.find<AuthSessionState>().isAuthenticated, isFalse);

    expect(find.text('LOGIN PAGE'), findsOneWidget);
    expect(find.text('Selamat Datang di KostKu'), findsNothing);
  });
}
